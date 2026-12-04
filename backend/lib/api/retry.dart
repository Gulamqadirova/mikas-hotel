/// P11 Step 6: qayta urinish muammoni og'irlashtirmasdan.
///
/// Ikki qoida va ulardan muhimroq uchinchisi.
///   backoff   har muvaffaqiyatsizlikdan keyin uzoqroq kuting: 100 ms, 200, 400 ... 3200 ms gacha
///   jitter    shu shiftgacha TASODIFIY vaqt kuting, birga qulagan mijozlar birga qaytib,
///             o'sha yuklamani qayta yaratmasin
///   deadline  keyingi kutish chaqiruvchi kutishni to'xtatgan paytdan o'tib ketsa to'xtang
///
/// Deadline ni ko'pchilik unutadi, va aynan u hech kim tinglamayotganda ham ishlayotgan retry siklini to'xtatadi.
/// U soat bilan o'lchanadi, shuning uchun urinishlarni ham, kutishlarni ham sanaydi.
library;

import 'dart:math';

const baseMs = 100;
const ceilingMs = 3200;

final _random = Random();

/// [operation] xatosiz tugaguncha yoki deadline gacha takrorlanadi. Oxirgi xato qayta tashlanadi:
/// byudjeti tugagan chaqiruvchiga sababi aytiladi, jim null berilmaydi.
/// [wait] shift bo'yicha pauzani tanlaydi, [sleep] uni oladi, [now] soatni millisekundda o'qiydi;
/// test ularni o'zinikiga almashtirib, kutishlarni uxlamasdan sanaydi.
Future<T> withBackoff<T>(
  Future<T> Function() operation, {
  required int deadlineMs,
  int Function(int ceiling)? wait,
  Future<void> Function(int ms)? sleep,
  int Function()? now,
}) async {
  final pick = wait ?? (int ceiling) => _random.nextInt(ceiling + 1); // full jitter: 0 dan shiftgacha
  final pause = sleep ?? (int ms) => Future<void>.delayed(Duration(milliseconds: ms));
  final clock = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final start = clock();
  var ceiling = baseMs;
  while (true) {
    try {
      return await operation();
    } catch (_) {
      final next = pick(ceiling);
      // Kutishdan OLDIN so'raymiz: deadline dan keyin tugaydigan kutish hech kim o'qimaydigan javobga sarf.
      // Soat urinish davomida ham yurgan.
      if (clock() - start + next > deadlineMs) rethrow;
      await pause(next);
      // Ikki barobar, shiftgacha: Dart da 2^n hisoblamaymiz, barcha kurs tillarida bir xil bo'lsin.
      ceiling = min(ceiling * 2, ceilingMs);
    }
  }
}
