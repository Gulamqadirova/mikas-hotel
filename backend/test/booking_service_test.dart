import 'dart:async';
// P04 dagi 8 ta xatti-harakat testi. P07 da faqat saqlash chaqiruvlari oldiga `await` qo'shildi.
import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/notifications/src/senders.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/reservations/src/in_memory_reservation_store.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:test/test.dart';

const r7 = Room('R7', 'Standard');
const r8 = Room('R8', 'Deluxe');
const maya = Guest('Maya', 'maya@example.com');
const omar = Guest('Omar', 'omar@example.com');
const nora = Guest('Nora', 'nora@example.com');

DateRange nov(int checkIn, int checkOut) =>
    DateRange(DateTime(2026, 11, checkIn), DateTime(2026, 11, checkOut));

/// Testlar uchun soxta sender: Confirmation oladi va uning reservationId sini eslab qoladi.
class FakeNotificationSender implements NotificationSender {
  final bool fail;
  final List<String> sent = [];

  FakeNotificationSender({this.fail = false});

  @override
  FutureOr<void> sendConfirmation(Confirmation confirmation) {
    if (fail) throw StateError('The mail server is down.');
    sent.add(confirmation.reservationId);
  }
}

/// Servisni quradigan yagona joy.
(BookingService, InMemoryReservationStore, FakeNotificationSender) newService(
    {bool failingSender = false}) {
  final store = InMemoryReservationStore();
  final sender = FakeNotificationSender(fail: failingSender);
  return (BookingService([r7, r8], store, sender), store, sender);
}

void main() {
  test('maya gets r7 when it is free', () async {
    final (service, _, _) = newService();
    expect((await service.reserve(maya, r7, nov(12, 14))).toString(),
        'Accepted R101');
  });

  test('omar is refused when a night is shared', () async {
    final (service, store, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect((await service.reserve(omar, r7, nov(13, 15))).toString(),
        'Unavailable');
    expect(await store.count(), 1);
  });

  test('nora can arrive on the day maya leaves', () async {
    final (service, _, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect((await service.reserve(nora, r7, nov(14, 16))).toString(),
        'Accepted R102');
  });

  test('check-out must be after check-in', () async {
    final (service, store, _) = newService();
    expect((await service.reserve(omar, r8, nov(15, 15))).toString(),
        'InvalidDates');
    expect(await store.count(), 0);
  });

  test('cancelling frees the room again', () async {
    final (service, _, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect(await service.cancel('R101'), isTrue);
    expect(await service.findFreeRooms(nov(12, 14)), contains(r7));
  });

  test('one confirmation per accepted booking', () async {
    final (service, _, sender) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    await service.reserve(omar, r7, nov(13, 15));
    await service.reserve(nora, r7, nov(14, 16));
    expect(sender.sent, ['R101', 'R102']);
  });

  // P12c: try/catch olib tashlandi. Yozib bo'lmagan tasdiq qadamni yiqitadi (outbox qatori bron bilan bir commit da).
  test('a confirmation that cannot be written fails the booking step', () async {
    final (service, _, _) = newService(failingSender: true);
    await expectLater(service.reserve(maya, r7, nov(12, 14)),
        throwsA(isA<StateError>()));
  });

  test('a held room is not free, and a released one is', () async {
    final (service, _, _) = newService();
    final held = await service.hold(maya, r7, nov(12, 14));
    expect(held.toString(), 'Held R101');
    expect((await service.hold(omar, r7, nov(13, 15))).toString(), 'Unavailable');

    await service.release('R101');

    expect((await service.hold(omar, r7, nov(13, 15))).toString(), 'Held R102');
  });

  test('sms confirmations need no change to booking service', () async {
    final sms = SmsNotificationSender();
    final service = BookingService([r7, r8], InMemoryReservationStore(), sms);
    await service.reserve(maya, r7, nov(12, 14));
    expect(sms.sent, 1);
  });

  // ---------------------------------------------------------------- P09
  test('two bookings at the same moment give the room one reservation',
      () async {
    // Step 1 poygasi test sifatida: ikkala so'rov ham tekshiruvdan o'tadi, faqat bittasi saqlanadi.
    final store = InMemoryReservationStore();
    final service = BookingService([r7, r8], store, FakeNotificationSender(),
        slowStep: const Duration(milliseconds: 300));
    final results = await Future.wait([
      service.reserve(maya, r7, nov(12, 14)),
      service.reserve(omar, r7, nov(12, 14)),
    ]);

    expect(results.map((r) => r.outcome).toList()..sort(),
        ['Accepted', 'Unavailable']);
    expect(await store.countConfirmed(r7, nov(12, 14)), 1);
  });

  test('the store refuses an overlapping save even without the pre-check',
      () async {
    // Oldindan tekshiruv qulaylik, va'da esa qoidaning o'zi: save() o'zi rad etishi shart.
    final store = InMemoryReservationStore();
    store.save(Reservation('R101', maya, r7, nov(12, 14)));

    expect(() => store.save(Reservation('R102', omar, r7, nov(13, 15))),
        throwsA(isA<OverlapRejected>()));
    expect(await store.countConfirmed(r7, nov(12, 14)), 1);
  });
}
