import 'dart:async';

/// Outbox qatori: "bir xat qarz" degan fakt, bron bilan bir xil darajada bardoshli.
class Note {
  final int id;
  final String event;
  final String reservationId;
  final Map<String, dynamic> payload;

  const Note(this.id, this.event, this.reservationId, this.payload);
}

/// Releyning bitta tranzaksiyasi: eng eskisini qulflaydi va yuborilgan deb belgilaydi.
abstract interface class OutboxTransaction {
  /// `SELECT ... WHERE NOT sent ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED`: ikki releyning bir xil qatorga
  /// tushmasligi uchun, qulflanganini o'tkazib yuboradi.
  FutureOr<Note?> lockNextUnsent();
  FutureOr<void> markSent(int noteId);
}

abstract interface class Outbox {
  Future<T> inTransaction<T>(Future<T> Function(OutboxTransaction tx) work);
}

/// Brokerga yozish. Redis Streams da bu XADD.
abstract interface class NoteBroker {
  FutureOr<void> publish(Note note);
}

/// Broker xabari: Redis ning stream yozuvi id si bilan (acknowledge uchun) va Note.
class ReceivedNote {
  final String entryId;
  final Note note;

  const ReceivedNote(this.entryId, this.note);
}

/// Brokerdan o'qish. Consumer guruhi: avval o'zining tasdiqlanmagan yozuvlari, keyin yangilari.
abstract interface class NoteConsumer {
  FutureOr<List<ReceivedNote>> read();
  FutureOr<void> acknowledge(ReceivedNote received);
}

/// Releyning bitta qadami va tsikli.
///
/// Tartib muhim: avval publish, KEYIN belgilash. Publish va belgilash orasida o'lsa, xabar ikki marta
/// chiqadi (kamida bir marta), hech qachon yo'qolmaydi. Teskari tartib xatni yo'qotardi.
class OutboxRelay {
  final Outbox _outbox;
  final NoteBroker _broker;
  final void Function(Note note) _beforeMark;
  final void Function(Object error) _report;
  Timer? _timer;
  bool _running = false;
  String? _lastError;

  OutboxRelay(this._outbox, this._broker,
      {void Function(Note note)? beforeMark, void Function(Object error)? report})
      : _beforeMark = beforeMark ?? ((_) {}),
        _report = report ?? ((error) => print('Outbox relay: $error'));

  /// Bitta yozuvni uzatadi. false: uzatadigan hech narsa yo'q.
  Future<bool> relayOne() => _outbox.inTransaction((tx) async {
        final note = await tx.lockNextUnsent();
        if (note == null) return false;
        await _broker.publish(note);
        _beforeMark(note); // HOTEL_CRASH_BEFORE_MARK shu yerda jarayonni to'xtatadi
        await tx.markSent(note.id);
        return true;
      });

  Future<void> drain() async {
    while (await relayOne()) {}
  }

  /// Har [every] da uzatadi, o'z ulanishida. Xato bir marta xabar qilinadi, keyingi tick qayta urinadi.
  void start({Duration every = const Duration(milliseconds: 200)}) {
    _timer = Timer.periodic(every, (_) async {
      if (_running) return;
      _running = true;
      try {
        await drain();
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

/// Testlar uchun xotiradagi outbox.
class InMemoryOutbox implements Outbox {
  final List<Note> notes = [];
  final Set<int> sent = {};
  int _next = 9001;

  Note add(String event, String reservationId, Map<String, dynamic> payload) {
    final note = Note(_next++, event, reservationId, payload);
    notes.add(note);
    return note;
  }

  @override
  Future<T> inTransaction<T>(Future<T> Function(OutboxTransaction tx) work) =>
      work(_Tx(this));
}

class _Tx implements OutboxTransaction {
  final InMemoryOutbox _outbox;
  _Tx(this._outbox);

  @override
  Note? lockNextUnsent() {
    for (final note in _outbox.notes) {
      if (!_outbox.sent.contains(note.id)) return note;
    }
    return null;
  }

  @override
  void markSent(int noteId) => _outbox.sent.add(noteId);
}
