import 'dart:async';

/// Kalitni egallashga urinishda server nimani topdi.
///
/// claimed = true: bu kalitni hech kim ishlatmagan, demak yangi so'rov, ishni bajaring.
/// claimed = false: kalit allaqachon bor, uning ostida saqlangan hash va javob bilan.
class KeyClaim {
  final bool claimed;
  final String? storedHash;
  final String? storedReservationId;

  const KeyClaim(this.claimed, [this.storedHash, this.storedReservationId]);
}

/// P11: idempotency kalitlari ombori.
///
/// U Reservations modulida, bronning yonida, bitta sabab bilan: kalit va bron BITTA tranzaksiyada
/// yozilishi kerak, ikki modul esa ikki baza ulanishi bilan buni va'da qila olmaydi.
abstract interface class IdempotencyStore {
  /// Kalitni egallashga urinadi. Kalit jadvalning primary key i, shuning uchun ikkinchi urinish
  /// ilova kodida emas, bazada to'qnashadi: bir vaqtdagi ikki urinish ham xavfsiz, ikkinchisi
  /// birinchi tranzaksiya tugashini kutadi va keyin kalit bandligini topadi.
  FutureOr<KeyClaim> claim(String key, String requestHash);

  /// Bron muvaffaqiyatli: bu kalit qaysi bronni berganini yozadi.
  FutureOr<void> complete(String key, String reservationId);

  /// Bron rad etildi, shuning uchun kalit qolmasligi kerak: keyingi urinish yana sinab ko'ra olsin.
  FutureOr<void> release(String key);

  /// P12c: saga "bron qilinmadi" deb hal qilgan bron kalitini bo'shatadi (kalit shu bron uchun yozilgan).
  FutureOr<void> releaseFor(String reservationId);
}
