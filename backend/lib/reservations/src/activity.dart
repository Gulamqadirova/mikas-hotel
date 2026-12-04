import 'dart:async';

/// Bitta xonaning bron faolligi: katalogda "bugun band", "so'nggi 24 soatda N marta bron qilindi".
class RoomActivity {
  /// Bugun kechasi xonada mehmon bor (Confirmed bron bugungi tunni qamraydi).
  final bool occupiedTonight;

  /// So'nggi 24 soatda yaratilgan (bekor qilinmagan) bronlar.
  final int bookings24h;
  final DateTime? lastBookedAt;

  const RoomActivity({this.occupiedTonight = false, this.bookings24h = 0, this.lastBookedAt});
}

/// Reservations ning ochiq kontrakti: katalog uchun faqat o'qiladigan statistika.
abstract interface class BookingActivity {
  FutureOr<Map<String, RoomActivity>> byRoom(DateTime now);
}
