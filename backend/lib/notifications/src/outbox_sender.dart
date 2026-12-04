import 'dart:convert';

import 'package:hotel_booking/notifications/src/confirmation.dart';
import 'package:hotel_booking/notifications/src/outbox.dart';
import 'package:postgres/postgres.dart';

/// Tasdiqni yuborish o'rniga bronning O'Z sessiyasida outbox qatorini yozadi: "xat qarz" fakti bron bilan
/// birga commit bo'ladi yoki birga yo'qoladi. Yozib bo'lmasa istisno chiqadi va bron qadami yiqiladi.
class OutboxNotificationSender implements NotificationSender {
  static const event = 'BookingConfirmed';
  final Session _session;

  OutboxNotificationSender(this._session);

  @override
  Future<void> sendConfirmation(Confirmation confirmation) async {
    await _session.execute(
      Sql.named('INSERT INTO outbox (event, reservation_id, payload) '
          'VALUES (@event, @reservation, CAST(CAST(@payload AS text) AS jsonb)) '
          'ON CONFLICT (reservation_id, event) DO NOTHING'),
      parameters: {
        'event': event,
        'reservation': confirmation.reservationId,
        'payload': jsonEncode(confirmation.toJson()),
      },
    );
  }
}

/// Releyning Postgres outbox i: har bir tranzaksiya o'z ulanishida (pool dan).
class PostgresOutbox implements Outbox {
  final Pool _pool;

  PostgresOutbox(this._pool);

  @override
  Future<T> inTransaction<T>(Future<T> Function(OutboxTransaction tx) work) =>
      _pool.runTx((session) => work(_PostgresTx(session)));
}

class _PostgresTx implements OutboxTransaction {
  final Session _session;
  _PostgresTx(this._session);

  @override
  Future<Note?> lockNextUnsent() async {
    final rows = await _session.execute(
        'SELECT id, event, reservation_id, CAST(payload AS text) FROM outbox '
        'WHERE NOT sent ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED');
    if (rows.isEmpty) return null;
    final row = rows.first;
    return Note(row[0] as int, row[1] as String, row[2] as String,
        jsonDecode(row[3] as String) as Map<String, dynamic>);
  }

  @override
  Future<void> markSent(int noteId) async {
    await _session.execute(
        Sql.named('UPDATE outbox SET sent = true WHERE id = @id'),
        parameters: {'id': noteId});
  }
}
