import 'dart:async';

class Room {
  final String number;
  final String type;

  const Room(this.number, this.type);

  // Raqami va turi bir xil ikki Room "bir xil xona" hisoblanadi.
  @override
  bool operator ==(Object other) =>
      other is Room && other.number == number && other.type == type;

  @override
  int get hashCode => Object.hash(number, type);
}

/// Rooms ning ochiq kontrakti: mehmonxona qaysi xonalarni sotadi.
/// P07 dan: all() keyinroq javob berishi mumkin (FutureOr), chunki PostgreSQL so'rovi asinxron.
abstract interface class RoomCatalog {
  FutureOr<List<Room>> all();
}
