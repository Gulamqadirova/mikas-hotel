import 'dart:async';

import 'package:hotel_booking/rooms/rooms.dart';

/// P12c: qabulxona qaysi xonalar bugun ishlamayotganini biladi (yorilgan quvur, buzilgan qulf).
/// U har safar jonli so'raladi: xona bronlanayotgan paytda ham ishdan chiqishi mumkin.
abstract interface class FrontDesk {
  FutureOr<bool> inService(Room room);
}

class InMemoryFrontDesk implements FrontDesk {
  final Set<String> outOfService = {};

  @override
  bool inService(Room room) => !outOfService.contains(room.number);
}
