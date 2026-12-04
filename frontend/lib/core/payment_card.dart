/// Bank kartasi tekshiruvi (Luhn, muddat, CVC) va formatlash. Karta raqami serverga yuborilmaydi.
/// Validatorlar tarjima kalitini qaytaradi (null: to'g'ri).
library;

enum CardBrand { visa, mastercard, humo, uzcard, unknown }

extension CardBrandLabel on CardBrand {
  String get label => switch (this) {
        CardBrand.visa => 'Visa',
        CardBrand.mastercard => 'Mastercard',
        CardBrand.humo => 'Humo',
        CardBrand.uzcard => 'Uzcard',
        CardBrand.unknown => 'Card',
      };
}

String digitsOnly(String text) => text.replaceAll(RegExp(r'\D'), '');

CardBrand brandOf(String number) {
  final digits = digitsOnly(number);
  if (digits.startsWith('9860')) return CardBrand.humo;
  if (digits.startsWith('8600') || digits.startsWith('5614')) return CardBrand.uzcard;
  if (digits.startsWith('4')) return CardBrand.visa;
  if (RegExp(r'^(5[1-5]|2[2-7])').hasMatch(digits)) return CardBrand.mastercard;
  return CardBrand.unknown;
}

bool luhnValid(String number) {
  final digits = digitsOnly(number);
  if (digits.length < 13 || digits.length > 19) return false;
  var sum = 0;
  var double = false;
  for (var i = digits.length - 1; i >= 0; i--) {
    var digit = digits.codeUnitAt(i) - 48;
    if (double) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
    double = !double;
  }
  return sum % 10 == 0;
}

/// Humo va Uzcard Luhn ni har doim ishlatmaydi: ular uchun faqat uzunlik tekshiriladi.
String? validateCardNumber(String? text) {
  final digits = digitsOnly(text ?? '');
  if (digits.isEmpty) return 'card.err.empty';
  final brand = brandOf(digits);
  if (brand == CardBrand.humo || brand == CardBrand.uzcard) {
    return digits.length == 16 ? null : 'card.err.length';
  }
  return luhnValid(digits) ? null : 'card.err.number';
}

/// "MM/YY", bugundan oldin emas.
String? validateExpiry(String? text, {DateTime? now}) {
  final match = RegExp(r'^(\d{2})\s*/\s*(\d{2})$').firstMatch(text?.trim() ?? '');
  if (match == null) return 'card.err.expiryFormat';
  final month = int.parse(match.group(1)!);
  final year = 2000 + int.parse(match.group(2)!);
  if (month < 1 || month > 12) return 'card.err.month';
  final today = now ?? DateTime.now();
  final lastDay = DateTime(year, month + 1, 0);
  if (lastDay.isBefore(DateTime(today.year, today.month, today.day))) {
    return 'card.err.expired';
  }
  return null;
}

String? validateCvc(String? text) {
  final digits = digitsOnly(text ?? '');
  return digits.length == 3 || digits.length == 4 ? null : 'card.err.cvc';
}

/// "4242424242424242" -> "4242 4242 4242 4242"
String groupCardNumber(String text) {
  final digits = digitsOnly(text);
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length && i < 19; i++) {
    if (i > 0 && i % 4 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

String last4(String number) {
  final digits = digitsOnly(number);
  return digits.length <= 4 ? digits : digits.substring(digits.length - 4);
}
