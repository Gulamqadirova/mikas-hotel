// P10: navbatli senderning uchta testi. Aniq bo'linish emas, chegara va'da qilgan narsa tekshiriladi:
// ishchi navbatda burst paytida navbat olishi yoki olmasligi runtime va ishga tushirishga bog'liq.
import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/notifications/src/queued.dart';
import 'package:hotel_booking/notifications/src/senders.dart';
import 'package:test/test.dart';

Confirmation confirmation(int number) => Confirmation(
      reservationId: 'R${100 + number}',
      guestEmail: 'guest$number@example.com',
      roomNumber: 'R7',
      checkIn: DateTime(2026, 12, 1),
      checkOut: DateTime(2026, 12, 2),
    );

void main() {
  test('a booking does not wait for a slow confirmation', () async {
    // Navbatning butun maqsadi: bir soniyalik email mehmonga bir soniya qimmatga tushmasin.
    final slow = EmailNotificationSender(sendDelay: const Duration(seconds: 1));
    final notifications = QueuedNotificationSender(slow, capacity: 10);

    final watch = Stopwatch()..start();
    notifications.sendConfirmation(confirmation(1));
    final handedOver = watch.elapsed;

    expect(handedOver, lessThan(const Duration(milliseconds: 100)),
        reason: 'emailni navbatga berish darhol bo\'lishi kerak');
    expect(slow.sent, 0, reason: 'va email hali yuborilmagan');
    expect(notifications.counts().accepted, 1);
    await notifications.close(drain: false);
  });

  test('a burst larger than the bound is refused and counted', () async {
    // O'ttizta tasdiq o'nta joyli navbatga. Ishchi burst paytida navbat olmaydi (Dart da burst
    // await siz tugaydi), shuning uchun bu yerda aniq bo'linish 10 va 20; baribir faqat
    // chegara va'da qilgan narsa tekshiriladi.
    final notifications = QueuedNotificationSender(
        EmailNotificationSender(sendDelay: const Duration(seconds: 1)),
        capacity: 10);

    for (var number = 0; number < 30; number++) {
      notifications.sendConfirmation(confirmation(number));
    }

    final counts = notifications.counts();
    expect(counts.accepted + counts.rejected, 30,
        reason: 'har bir tasdiq hisobga olingan');
    expect(counts.queued, lessThanOrEqualTo(10),
        reason: 'navbat chegarasidan oshmaydi');
    expect(counts.rejected, greaterThan(0), reason: 'chegara haqiqatan rad etdi');
    final inFlight = counts.accepted - counts.completed - counts.queued;
    expect(inFlight, inInclusiveRange(0, 1),
        reason: 'har bir ishchida ko\'pi bilan bitta ish havoda');
    await notifications.close(drain: false);
  });

  test('a drained shutdown finishes everything it accepted', () async {
    // accepted == completed va navbatda hech narsa yo'q: "hech kimga email qarz emas" shuni anglatadi.
    final email =
        EmailNotificationSender(sendDelay: const Duration(milliseconds: 20));
    final notifications = QueuedNotificationSender(email, capacity: 10);
    for (var number = 0; number < 10; number++) {
      notifications.sendConfirmation(confirmation(number));
    }

    await notifications.close(drain: true);

    final counts = notifications.counts();
    expect(counts.accepted, 10);
    expect(counts.completed, 10);
    expect(counts.queued, 0);
    expect(email.sent, 10);
  });
}
