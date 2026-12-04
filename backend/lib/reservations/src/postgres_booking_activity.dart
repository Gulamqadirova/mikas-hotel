import 'package:hotel_booking/reservations/reservations.dart';
import 'package:postgres/postgres.dart' hide DateRange; // bizning DateRange (Reservations) bilan to'qnashmasin

/// Katalog uchun bron faolligi, bitta so'rov bilan: xona bo'yicha guruhlangan.
class PostgresBookingActivity implements BookingActivity {
  final Session _session;

  PostgresBookingActivity(this._session);

  @override
  Future<Map<String, RoomActivity>> byRoom(DateTime now) async {
    final rows = await _session.execute(
      Sql.named("SELECT room, "
          "bool_or(status = 'Confirmed' AND check_in <= CAST(@today AS date) AND check_out > CAST(@today AS date)), "
          "count(*) FILTER (WHERE created_at > CAST(@now AS timestamptz) - interval '24 hours'), "
          "CAST(extract(epoch FROM max(created_at)) * 1000 AS bigint) "
          "FROM reservations WHERE status <> 'Cancelled' GROUP BY room"),
      parameters: {
        'today': '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        'now': now.toUtc().toIso8601String(),
      },
    );
    return {
      for (final row in rows)
        row[0] as String: RoomActivity(
          occupiedTonight: row[1] == true,
          bookings24h: row[2] as int,
          lastBookedAt: row[3] == null ? null : DateTime.fromMillisecondsSinceEpoch(row[3] as int),
        ),
    };
  }
}
