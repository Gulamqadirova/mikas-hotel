import 'package:hotel_booking/rooms/rooms.dart';
import 'package:postgres/postgres.dart';

/// Mehmonxona xonalarini PostgreSQL dan o'qiydi. Uni faqat wiring (main.dart) yaratadi.
class PostgresRoomCatalog implements RoomCatalog {
  final Session _session;

  PostgresRoomCatalog(this._session);

  @override
  Future<List<Room>> all() async {
    final result =
        await _session.execute('SELECT number, type FROM rooms ORDER BY number');
    return [for (final row in result) Room(row[0] as String, row[1] as String)];
  }
}
