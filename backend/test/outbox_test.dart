import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/notifications/src/senders.dart';
import 'package:test/test.dart';

class CrashBeforeMark implements Exception {}

/// Broker publish paytida note belgilanganmi yoki yo'qmi, shuni eslab qoladi.
class SpyBroker extends InMemoryBroker {
  final InMemoryOutbox outbox;
  final List<bool> markedWhenPublished = [];

  SpyBroker(this.outbox);

  @override
  void publish(Note note) {
    markedWhenPublished.add(outbox.sent.contains(note.id));
    super.publish(note);
  }
}

const payload = {
  'reservationId': 'R101',
  'guestEmail': 'maya@example.com',
  'roomNumber': 'R7',
  'checkIn': '2026-11-12',
  'checkOut': '2026-11-14',
};

void main() {
  test('the relay publishes a note before it marks it sent', () async {
    final outbox = InMemoryOutbox()..add('BookingConfirmed', 'R101', payload);
    final broker = SpyBroker(outbox);

    final relayed = await OutboxRelay(outbox, broker).relayOne();

    expect(relayed, isTrue);
    expect(broker.markedWhenPublished, [false], reason: 'avval publish, keyin belgilash');
    expect(outbox.sent, {9001});
  });

  test('a relay that dies before marking publishes again: at least once', () async {
    final outbox = InMemoryOutbox()..add('BookingConfirmed', 'R101', payload);
    final broker = SpyBroker(outbox);
    final dying = OutboxRelay(outbox, broker, beforeMark: (_) => throw CrashBeforeMark());

    await expectLater(dying.relayOne(), throwsA(isA<CrashBeforeMark>()));
    expect(outbox.sent, isEmpty, reason: 'belgilanmagan: qarz hali turibdi');

    await OutboxRelay(outbox, broker).relayOne(); // qayta ishga tushgan ilova

    expect(broker.published.length, 2, reason: 'bir xabar ikki marta chiqdi, yo\'qolmadi');
    expect(outbox.sent, {9001});
  });

  test('a note handed over twice sends one email', () async {
    final outbox = InMemoryOutbox();
    final broker = InMemoryBroker();
    final note = outbox.add('BookingConfirmed', 'R101', payload);
    broker.publish(note);
    broker.publish(note); // bir xabar ikki marta keldi
    final sender = EmailNotificationSender();
    final lines = <String>[];
    final service = EmailService(broker, InMemoryEmailLog(), sender, say: lines.add);

    await service.pump();

    expect(sender.sent, 1);
    expect(lines, [
      'Email for R101 sent (note 9001).',
      'Note 9001 again: already handled, no second email.',
    ]);
    expect(broker.read(), isEmpty, reason: 'ikkalasi ham tasdiqlandi');
  });

  test('a confirmation survives the trip as JSON', () {
    final confirmation = Confirmation.fromJson(payload);

    expect(confirmation.toJson(), payload);
    expect(confirmation.checkOut, DateTime(2026, 11, 14));
  });
}
