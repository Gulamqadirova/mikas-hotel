import 'dart:async';

enum ChargeStatus {
  charged,
  declined,

  /// Karta kompaniyasi javob bermadi: pul o'tdimi yoki yo'qmi, hech kim bilmaydi.
  unavailable,
}

enum RefundStatus {
  refunded,

  /// Qayta urinish yordam bermaydi: karta yopilgan. Buni odam hal qiladi.
  refused,
  unavailable,
}

/// P12c: karta kompaniyasi boshqa kompaniyaning tizimi. U har bir chaqiruvni darhol commit qiladi va
/// hech qachon tranzaksiyani ochiq tutmaydi, shuning uchun ikki fazali commit unga to'g'ri kelmaydi.
/// Ikkala chaqiruv ham mehmonxona yasagan so'rov id si bilan keladi: ko'rilgan id ga kompaniya o'z yozuvidan
/// javob beradi va pulni ikki marta olmaydi.
abstract interface class CardCompany {
  FutureOr<ChargeStatus> charge(
      String requestId, String reservationId, String guestEmail, num amount);

  /// [chargeRequest] shu qaytarim tegishli bo'lgan olish so'rovi id si. Hech qachon olinmagan olish
  /// "void" qilinadi va Refunded deb javob beriladi: keyin kelgan olish Declined bo'ladi.
  FutureOr<RefundStatus> refund(String requestId, String chargeRequest,
      String reservationId, String guestEmail, num amount);
}

/// Karta kompaniyasi yangi mehmon kartasini birinchi to'lovda ochadi, shuncha limit bilan (EUR).
/// Bu simulyatsiya: haqiqiy to'lov provayderi (Stripe, Payme, Click) shu kontrakt orqasiga ulanadi.
const newCardLimit = 5000;

/// db/payments.sql dagi to'rt mehmon hisobi (kurs ssenariylari: Ali da 100 EUR, shuning uchun rad etiladi).
const startingBalances = <String, num>{
  'maya@example.com': 500,
  'omar@example.com': 500,
  'nora@example.com': 500,
  'ali@example.com': 100,
};
