// P06: P05 dagi uchta qoida tekshiruvga aylandi. Taqiqlangan bog'liqlik testni yiqitadi.
// Dart da bu kichik testlar import/export satrlarini o'qiydi. `dart test` loyiha ildizidan ishga tushiriladi.
import 'dart:io';

import 'package:test/test.dart';

const modules = ['rooms', 'reservations', 'payments', 'notifications'];

/// Moduldagi barcha .dart fayllardagi import/export satrlari: "fayl: satr".
List<String> importLines(String module) {
  final result = <String>[];
  for (final entity in Directory('lib/$module').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    for (final line in entity.readAsLinesSync()) {
      final trimmed = line.trim();
      if (trimmed.startsWith('import ') || trimmed.startsWith('export ')) {
        result.add('${entity.path}: $trimmed');
      }
    }
  }
  return result;
}

/// Taqiqlangan namunaga mos kelgan satrlar (bo'sh bo'lsa, qoida saqlangan).
List<String> violations(List<String> sources, RegExp forbidden) => [
      for (final module in sources)
        ...importLines(module).where((line) => forbidden.hasMatch(line)),
    ];

void main() {
  test('1 · Reservations uses only the public contracts of other modules', () {
    // Boshqa modulning ichki (src/) kodini import qilish taqiqlangan.
    final found = violations(['reservations'],
        RegExp(r'hotel_booking/(rooms|payments|notifications)/src/'));
    expect(found, isEmpty, reason: found.join('\n'));
  });

  test('2 · Rooms does not depend on any other module', () {
    final found = violations(['rooms'],
        RegExp(r'hotel_booking/(reservations|payments|notifications)/'));
    expect(found, isEmpty, reason: found.join('\n'));
  });

  test('3 · Payments and Notifications do not depend on Reservations', () {
    final found = violations(
        ['payments', 'notifications'], RegExp(r'hotel_booking/reservations/'));
    expect(found, isEmpty, reason: found.join('\n'));
  });

  test('the four module folders exist', () {
    for (final module in modules) {
      expect(Directory('lib/$module').existsSync(), isTrue);
      expect(File('lib/$module/$module.dart').existsSync(), isTrue,
          reason: 'Ochiq kontrakt fayli yo\'q: lib/$module/$module.dart');
    }
  });
}
