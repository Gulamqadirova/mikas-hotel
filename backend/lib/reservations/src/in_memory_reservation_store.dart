import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/rooms.dart';

/// Bronlarni ro'yxatda saqlaydi. P07 xuddi shu metodlar bilan PostgreSQL store qo'shadi.
class InMemoryReservationStore implements ReservationStore, BookingActivity {
  final List<Reservation> _rows = [];

  @override
  int count() => _rows.length;

  @override
  bool hasOverlap(Room room, DateRange stay) =>
      _rows.any((row) => row.blocks(room, stay));

  @override
  String nextReservationId() => 'R${101 + _rows.length}';

  /// Dart bitta isolate'da ishlaydi va tekshirish bilan qo'shish orasida `await` yo'q,
  /// shuning uchun orasiga boshqa so'rov kira olmaydi: bu store'ning "exclusion constraint" i.
  @override
  void save(Reservation reservation) {
    if (hasOverlap(reservation.room, reservation.stay)) {
      throw OverlapRejected(
          '${reservation.room.number} already holds a reservation for these nights.');
    }
    _rows.add(reservation);
  }

  @override
  Reservation? find(String id) {
    for (final row in _rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  @override
  List<Reservation> findByEmail(String email) => [
        for (final row in _rows.reversed)
          if (row.guest.email.toLowerCase() == email.toLowerCase()) row,
      ];

  @override
  int countConfirmed(Room room, DateRange stay) =>
      _rows.where((row) => row.blocks(room, stay)).length;

  /// (reservation, kept matn, kept versiya, other matn, other versiya): testlar clashes jadvalini shundan o'qiydi.
  final List<(String, String?, Map<String, int>, String?, Map<String, int>)>
      clashes = [];

  @override
  SpecialRequestState? lockSpecialRequest(String id) {
    final row = find(id);
    return row == null
        ? null
        : SpecialRequestState(
            row.status.label, row.specialRequest, Map.of(row.version));
  }

  @override
  void writeSpecialRequest(String id, String? text, Map<String, int> version) {
    final row = find(id)!;
    row.specialRequest = text;
    row.version = Map.of(version);
  }

  @override
  void keepClash(String id, SpecialRequestState kept, String? otherText,
      Map<String, int> otherVersion) {
    final repeat = clashes.any((c) =>
        c.$1 == id && c.$4 == otherText && _same(c.$5, otherVersion));
    if (!repeat) clashes.add((id, kept.text, Map.of(kept.version), otherText, Map.of(otherVersion)));
  }

  static bool _same(Map<String, int> a, Map<String, int> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  @override
  Map<String, RoomActivity> byRoom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final tonight = DateRange(today, today.add(const Duration(days: 1)));
    final result = <String, RoomActivity>{};
    for (final row in _rows) {
      if (row.status == ReservationStatus.cancelled) continue;
      final number = row.room.number;
      final before = result[number] ?? const RoomActivity();
      final recent = now.difference(row.createdAt) <= const Duration(hours: 24);
      final last = before.lastBookedAt;
      result[number] = RoomActivity(
        occupiedTonight: before.occupiedTonight ||
            (row.status == ReservationStatus.confirmed && row.stay.overlaps(tonight)),
        bookings24h: before.bookings24h + (recent ? 1 : 0),
        lastBookedAt: last == null || row.createdAt.isAfter(last) ? row.createdAt : last,
      );
    }
    return result;
  }
}
