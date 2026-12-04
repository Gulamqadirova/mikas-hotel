import 'package:hotel_app/core/settings.dart';

/// Backend narxlarni EUR da beradi (kursdagi depozit: tuniga 120 EUR). Ilova ularni tanlangan tilning
/// valyutasida ko'rsatadi. Kurslar TAXMINIY va shu yerda sozlanadi; to'lov baribir backend da EUR da yechiladi.
class Currency {
  final String code;
  final String symbol;
  final double perEur;
  final bool symbolFirst;
  final String groupSeparator;

  /// Shu birlikkacha yaxlitlanadi (masalan so'm mingtagacha).
  final int roundTo;

  const Currency({
    required this.code,
    required this.symbol,
    required this.perEur,
    required this.symbolFirst,
    required this.groupSeparator,
    this.roundTo = 1,
  });

  static const uzs = Currency(
      code: 'UZS', symbol: "so'm", perEur: 14300, symbolFirst: false, groupSeparator: ' ', roundTo: 1000);
  static const usd = Currency(code: 'USD', symbol: r'$', perEur: 1.16, symbolFirst: true, groupSeparator: ',');
  static const rub = Currency(code: 'RUB', symbol: '₽', perEur: 92, symbolFirst: false, groupSeparator: ' ', roundTo: 10);
  static const krw = Currency(code: 'KRW', symbol: '₩', perEur: 1650, symbolFirst: true, groupSeparator: ',', roundTo: 100);

  static Currency of(AppLang lang) => switch (lang) {
        AppLang.uz => uzs,
        AppLang.en => usd,
        AppLang.ru => rub,
        AppLang.ko => krw,
      };

  /// EUR summani shu valyutada yozadi: "2 145 000 so'm", "$174", "13 800 ₽", "₩247,500".
  String format(num eur) {
    final amount = (eur * perEur / roundTo).round() * roundTo;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(groupSeparator);
      buffer.write(digits[i]);
    }
    final number = '${amount < 0 ? '-' : ''}$buffer';
    return symbolFirst ? '$symbol$number' : '$number $symbol';
  }
}
