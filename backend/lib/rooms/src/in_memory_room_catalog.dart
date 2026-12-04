import 'package:hotel_booking/rooms/rooms.dart';

/// Xonalarni ro'yxatda saqlaydi. Uni faqat main.dart (wiring) yaratadi.
class InMemoryRoomCatalog implements RoomCatalog {
  final List<Room> _rooms;

  InMemoryRoomCatalog(List<Room> rooms) : _rooms = List.of(rooms);

  @override
  List<Room> all() => List.of(_rooms);
}
