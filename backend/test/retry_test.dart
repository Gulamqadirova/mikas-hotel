// P11 Step 6: qayta urinish yordamchisi deadline da to'xtaydi. Kutish shiftga qotirilgan va uxlash
// sanaladi, shuning uchun test millisekundda ishlaydi va javobi aniq.
import 'package:hotel_booking/api/retry.dart';
import 'package:test/test.dart';

void main() {
  test('the retry helper stops at its deadline', () async {
    var attempts = 0, slept = 0, clock = 0, attemptMs = 0;

    Future<String> operation() async {
      attempts++;
      clock += attemptMs;
      throw StateError('the server never answered');
    }

    Future<void> sleep(int ms) async {
      slept += ms;
      clock += ms;
    }

    // Doim muvaffaqiyatsiz, shuning uchun uni faqat deadline to'xtata oladi.
    await expectLater(
        withBackoff(operation,
            deadlineMs: 1000,
            wait: (ceiling) => ceiling,
            sleep: sleep,
            now: () => clock),
        throwsA(isA<StateError>()));
    expect(attempts, 4,
        reason: '100, 200, 400 kutish 1000 ms ga sig\'adi; to\'rtinchidan keyingi 800 sig\'maydi');
    expect(slept, 700, reason: '100 + 200 + 400, keyin to\'xtadi');

    // Endi har bir urinish 300 ms da muvaffaqiyatsiz bo'ladi: eski deadline faqat uxlashni sanardi.
    attempts = 0;
    slept = 0;
    clock = 0;
    attemptMs = 300;
    await expectLater(
        withBackoff(operation,
            deadlineMs: 1000,
            wait: (ceiling) => ceiling,
            sleep: sleep,
            now: () => clock),
        throwsA(isA<StateError>()));
    expect(attempts, 3,
        reason: '300, 700, 1200 da tugaydi; 1200 da 400 ms kutish 1000 dan o\'tadi');
    expect(slept, 300, reason: '100 + 200, keyin to\'xtadi');
  });
}
