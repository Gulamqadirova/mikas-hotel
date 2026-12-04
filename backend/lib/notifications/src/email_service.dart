import 'dart:async';

import 'package:hotel_booking/notifications/src/confirmation.dart';
import 'package:hotel_booking/notifications/src/outbox.dart';
import 'package:postgres/postgres.dart';

/// Yozib qo'yadi, qaysi xabar id lari bilan xat allaqachon ketgan. Bir xabar ikki marta kelishi mumkin:
/// shu jadval xatni ikki marta chiqarmaydi.
abstract interface class EmailLog {
  /// Xabar birinchi marta bo'lsa [send] ni bajaradi va true qaytaradi; ko'rilgan bo'lsa false (xat yuborilmaydi).
  /// [send] yiqilsa yozuv qolmaydi: xabar tasdiqlanmaydi va qayta keladi.
  Future<bool> once(int noteId, String reservationId, Future<void> Function() send);
}

class InMemoryEmailLog implements EmailLog {
  final Set<int> handled = {};

  @override
  Future<bool> once(int noteId, String reservationId, Future<void> Function() send) async {
    if (handled.contains(noteId)) return false;
    await send();
    handled.add(noteId);
    return true;
  }
}

/// emails jadvali hotel bazasida: yozuv, yuborish, commit; faqat undan keyin tasdiqlash (ack).
class PostgresEmailLog implements EmailLog {
  final Pool _pool;

  PostgresEmailLog(this._pool);

  @override
  Future<bool> once(int noteId, String reservationId, Future<void> Function() send) =>
      _pool.runTx((tx) async {
        final recorded = await tx.execute(
            Sql.named('INSERT INTO emails (note_id, reservation_id) VALUES (@note, @reservation) '
                'ON CONFLICT (note_id) DO NOTHING RETURNING note_id'),
            parameters: {'note': noteId, 'reservation': reservationId});
        if (recorded.isEmpty) return false;
        await send(); // yuborish yozuvdan keyin, commit dan oldin; xat ketib commit bo'lmasa, xabar qayta keladi
        return true;
      });
}

/// Brokerdan xabarlarni oladi va har biri uchun bitta xat yuboradi. Ack commit dan keyin.
class EmailService {
  final NoteConsumer _consumer;
  final EmailLog _log;
  final NotificationSender _sender;
  final void Function(String line) _say;
  final void Function(Object error) _report;
  Timer? _timer;
  bool _running = false;
  String? _lastError;

  EmailService(this._consumer, this._log, this._sender,
      {void Function(String line)? say, void Function(Object error)? report})
      : _say = say ?? ((line) => print(line)),
        _report = report ?? ((error) => print('Email service: $error'));

  Future<void> handle(ReceivedNote received) async {
    final note = received.note;
    final first = await _log.once(note.id, note.reservationId, () async {
      await _sender.sendConfirmation(Confirmation.fromJson(note.payload));
    });
    _say(first
        ? 'Email for ${note.reservationId} sent (note ${note.id}).'
        : 'Note ${note.id} again: already handled, no second email.');
    await _consumer.acknowledge(received);
  }

  /// Bir o'qish: nechta xabar bajarildi.
  Future<int> pump() async {
    final batch = await _consumer.read();
    for (final received in batch) {
      await handle(received);
    }
    return batch.length;
  }

  void start({Duration every = const Duration(milliseconds: 200)}) {
    _timer = Timer.periodic(every, (_) async {
      if (_running) return;
      _running = true;
      try {
        while (await pump() > 0) {}
        _lastError = null;
      } catch (error) {
        if (_lastError != '$error') _report(error);
        _lastError = '$error';
      } finally {
        _running = false;
      }
    });
  }

  void stop() => _timer?.cancel();
}

/// Testlar uchun xotiradagi broker: publish dan keyin ack kelmaguncha xabar "kutilmoqda" qoladi.
class InMemoryBroker implements NoteBroker, NoteConsumer {
  final List<Note> published = [];
  final Set<String> _acked = {};

  @override
  void publish(Note note) => published.add(note);

  @override
  List<ReceivedNote> read() => [
        for (var i = 0; i < published.length; i++)
          if (!_acked.contains('$i')) ReceivedNote('$i', published[i]),
      ];

  @override
  void acknowledge(ReceivedNote received) => _acked.add(received.entryId);
}
