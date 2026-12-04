import 'package:hotel_booking/reservations/reservations.dart';

/// Kalitlarni xaritada saqlaydi, InMemoryReservationStore bronlarni ro'yxatda saqlagani kabi.
/// Testlar shuni ishlatadi; haqiqiy ilova PostgresIdempotencyStore ni.
///
/// Dart bitta isolate'da ishlaydi va tekshirish bilan qo'shish orasida `await` yo'q, shuning uchun
/// ikkita bir vaqtdagi egallash ikkalasi muvaffaqiyatli bo'la olmaydi: bu store'ning primary key i.
class InMemoryIdempotencyStore implements IdempotencyStore {
  // kalit -> (so'rov hashi, bron yaratilgach reservation id)
  final Map<String, (String, String?)> _keys = {};

  @override
  KeyClaim claim(String key, String requestHash) {
    final stored = _keys[key];
    if (stored != null) return KeyClaim(false, stored.$1, stored.$2);
    _keys[key] = (requestHash, null);
    return const KeyClaim(true);
  }

  @override
  void complete(String key, String reservationId) {
    _keys[key] = (_keys[key]!.$1, reservationId);
  }

  @override
  void release(String key) => _keys.remove(key);

  @override
  void releaseFor(String reservationId) =>
      _keys.removeWhere((_, value) => value.$2 == reservationId);
}
