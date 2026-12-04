import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:postgres/postgres.dart' hide DateRange; // bizning DateRange (Reservations) bilan to'qnashmasin

/// rooms.in_service ni chaqiruvchining sessiyasida o'qiydi, shuning uchun javob shu tranzaksiyaning bir qismi.
class PostgresFrontDesk implements FrontDesk {
  final Session _session;

  PostgresFrontDesk(this._session);

  @override
  Future<bool> inService(Room room) async {
    final rows = await _session.execute(
      Sql.named('SELECT in_service FROM rooms WHERE number = @room'),
      parameters: {'room': room.number},
    );
    return rows.isNotEmpty && rows.first[0] == true;
  }
}
