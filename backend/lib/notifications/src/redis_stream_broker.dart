import 'dart:convert';

import 'package:hotel_booking/notifications/src/outbox.dart';
import 'package:redis/redis.dart';

/// Redis Streams: stream `notes`, guruh `email`, iste'molchi `hotel`. Redis diskka har yozuvda yozadi
/// (appendfsync always), shuning uchun u qabul qilgan xabar broker qayta ishga tushsa ham qoladi.
class RedisStreamBroker implements NoteBroker, NoteConsumer {
  static const stream = 'notes', group = 'email', consumer = 'hotel';

  final Future<Command> Function() _connect;
  Command? _command;

  RedisStreamBroker(this._connect);

  Future<Command> _cmd() async => _command ??= await _connect();

  /// Xato bo'lsa ulanish tashlab yuboriladi: keyingi chaqiruv yangisini ochadi (reconnect).
  Future<T> _run<T>(Future<T> Function(Command command) body) async {
    try {
      return await body(await _cmd());
    } catch (_) {
      _command = null;
      rethrow;
    }
  }

  /// Guruhni 0 dan yaratadi (mkstream): broker bo'sh bo'lsa ham. Mavjud bo'lsa BUSYGROUP xatosini yutadi.
  Future<void> ensureGroup() => _run((command) async {
        try {
          await command.send_object(
              ['XGROUP', 'CREATE', stream, group, '0', 'MKSTREAM']);
        } catch (error) {
          if (!'$error'.contains('BUSYGROUP')) rethrow;
        }
      });

  @override
  Future<void> publish(Note note) => _run((command) async {
        await command.send_object([
          'XADD', stream, '*',
          'note_id', '${note.id}',
          'event', note.event,
          'reservation_id', note.reservationId,
          'payload', jsonEncode(note.payload),
        ]);
      });

  /// Avval o'zining tasdiqlanmagan yozuvlari (0), keyin yangilari (>), eng ko'pi 10 ta.
  @override
  Future<List<ReceivedNote>> read() => _run((command) async {
        final pending = await _readFrom(command, '0');
        return pending.isNotEmpty ? pending : await _readFrom(command, '>');
      });

  Future<List<ReceivedNote>> _readFrom(Command command, String from) async {
    final reply = await command.send_object([
      'XREADGROUP', 'GROUP', group, consumer, 'COUNT', '10', 'STREAMS', stream, from,
    ]);
    // [[stream, [[entryId, [field, value, field, value...]], ...]]] yoki null.
    // Dart `redis` paketi bo'sh massivni null deb qaytarishi mumkin: har darajani tekshiramiz.
    if (reply is! List || reply.isEmpty) return [];
    final streamReply = reply.first;
    if (streamReply is! List || streamReply.length < 2) return [];
    final entries = streamReply[1];
    if (entries is! List) return [];
    return [
      for (final entry in entries)
        if (entry is List && entry.length > 1 && entry[1] is List) _toReceived(entry),
    ];
  }

  ReceivedNote _toReceived(List entry) {
    final fields = <String, String>{};
    final flat = entry[1] as List;
    for (var i = 0; i + 1 < flat.length; i += 2) {
      fields['${flat[i]}'] = '${flat[i + 1]}';
    }
    return ReceivedNote(
        '${entry[0]}',
        Note(int.parse(fields['note_id']!), fields['event']!,
            fields['reservation_id']!,
            jsonDecode(fields['payload']!) as Map<String, dynamic>));
  }

  @override
  Future<void> acknowledge(ReceivedNote received) => _run((command) async {
        await command.send_object(['XACK', stream, group, received.entryId]);
      });
}
