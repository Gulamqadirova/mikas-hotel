import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/payments/payments.dart';
import 'package:hotel_booking/payments/src/in_memory_card_company.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/reservations/src/in_memory_idempotency_store.dart';
import 'package:hotel_booking/reservations/src/in_memory_reservation_store.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:test/test.dart';

const r8 = Room('R8', 'Deluxe');
const nora = Guest('Nora', 'nora@example.com');
const ali = Guest('Ali', 'ali@example.com');

final stay = DateRange(DateTime(2026, 11, 20), DateTime(2026, 11, 22));

class CountingSender implements NotificationSender {
  final List<String> sent = [];

  @override
  void sendConfirmation(Confirmation confirmation) =>
      sent.add(confirmation.reservationId);
}

class Crash implements Exception {
  final String request;
  Crash(this.request);
}

/// Bitta mehmonxona: store, kalitlar, saga_runs, qabulxona, karta kompaniyasi: unda qurilgan har bir saga uchun umumiy.
class Hotel {
  final store = InMemoryReservationStore();
  final keys = InMemoryIdempotencyStore();
  final runs = InMemorySagaLog();
  final desk = InMemoryFrontDesk();
  final card = InMemoryCardCompany();
  final sender = CountingSender();

  BookingSaga saga({void Function(String)? afterCharge}) {
    final service = BookingService([r8], store, sender, frontDesk: desk);
    return BookingSaga(
        <T>(work) => work(HotelWork(service, keys, runs)), card,
        afterCharge: afterCharge);
  }

  String state([String id = 'R101']) => runs.find(id)!.state;
}

void main() {
  test('a booking that goes well ends done with one charge', () async {
    final hotel = Hotel();

    final answer = await hotel.saga().book(nora, r8, stay);

    expect(answer.outcome, SagaOutcome.booked);
    expect(hotel.state(), 'done');
    expect(hotel.store.find('R101')!.status, ReservationStatus.confirmed);
    expect(hotel.card.charges, {'c-R101': ('charge', 240)});
    expect(hotel.sender.sent, ['R101']);
  });

  test('a declined deposit lets the room go and frees the key', () async {
    final hotel = Hotel();

    final answer =
        await hotel.saga().book(ali, r8, stay, key: 'k-ali', requestHash: 'ali');

    expect(answer.outcome, SagaOutcome.depositDeclined);
    expect(hotel.state(), 'compensated');
    expect(hotel.store.find('R101')!.status, ReservationStatus.cancelled);
    expect(hotel.keys.claim('k-ali', 'ali').claimed, isTrue,
        reason: 'keyingi urinish shu kalit bilan yangidan bron qiladi');
  });

  test('a room that goes out of service is refunded and let go', () async {
    final hotel = Hotel();

    // Olish bilan tasdiqlash orasida qabulxona R8 ni ishdan chiqaradi.
    final answer = await hotel
        .saga(afterCharge: (_) => hotel.desk.outOfService.add('R8'))
        .book(nora, r8, stay);

    expect(answer.outcome, SagaOutcome.roomWithdrawn);
    expect(hotel.state(), 'compensated');
    expect(hotel.store.find('R101')!.status, ReservationStatus.cancelled);
    expect(hotel.card.calls, ['charge c-R101', 'refund r-R101']);
    expect(hotel.card.balances['nora@example.com'], 500,
        reason: 'olindi, keyin qaytarildi');
  });

  test('a refund the card refuses leaves the run stuck for a person', () async {
    final hotel = Hotel();

    final answer = await hotel.saga(afterCharge: (_) {
      hotel.desk.outOfService.add('R8');
      hotel.card.closed.add('nora@example.com');
    }).book(nora, r8, stay);

    expect(answer.outcome, SagaOutcome.roomWithdrawn,
        reason: 'mehmonga nima hal qilingani aytiladi');
    expect(hotel.state(), 'stuck');
    expect(hotel.runs.find('R101')!.note,
        'refund r-R101 refused: the card is closed');
    expect(hotel.store.find('R101')!.status, ReservationStatus.cancelled,
        reason: 'xona pulni kutmaydi');
    expect(hotel.card.balances['nora@example.com'], 260, reason: '240 hali qarz');
  });

  test('a run resumed after a crash charges the card once', () async {
    final hotel = Hotel();

    await expectLater(
        hotel.saga(afterCharge: (request) => throw Crash(request)).book(nora, r8, stay),
        throwsA(isA<Crash>())); // olindi, keyin ilova o'ldi
    expect(hotel.state(), 'room_reserved', reason: 'run olish haqida eshitmadi');

    final resumed = await hotel.saga().resumeUnfinished(); // qayta ishga tushgan ilova

    expect(resumed, [('R101', 'room_reserved', 'done')]);
    expect(hotel.card.calls, ['charge c-R101', 'charge c-R101'],
        reason: 'bir xil so\'rov id, qayta yuborildi');
    expect(hotel.card.charges, {'c-R101': ('charge', 240)}, reason: 'va bir marta olindi');
  });

  test('a refund of a charge the card company never received voids it', () {
    final card = InMemoryCardCompany();

    final refunded = card.refund('r-R101', 'c-R101', 'R101', 'nora@example.com', 240);
    final late = card.charge('c-R101', 'R101', 'nora@example.com', 240);

    expect(refunded, RefundStatus.refunded);
    expect(late, ChargeStatus.declined, reason: 'yo\'ldagi olish void ga uchraydi');
    expect(card.balances['nora@example.com'], 500);
  });
}
