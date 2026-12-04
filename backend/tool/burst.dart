/// P10 vositasi. Yakuniy ilovada ham ishlaydi: 30 ta bron yuboradi; xatlar endi outbox orqali ketadi (P12c),
/// shuning uchun GET /stats da navbat hisoblagichlari yo'q va rad etilganlar 0 bo'ladi.
/// O'ttizta bronni imkon qadar tez yuboradi, so'ng GET /stats ni o'qiydi.
///
/// dart run tool/burst.dart
///
/// Har bir bron boshqa xona va boshqa kecha uchun: R7 va R8, bir kecha, 1-15 dekabr, shuning uchun
/// P09 ning exclusion constraint i bo'yicha hammasi qonuniy va bron qoidasi hech nimani rad etmaydi.
/// Bu yerda rad etilgan narsani notification navbati rad etgan, aynan shu o'lchanyapti.
///
/// Avval ilovani HOTEL_EMAIL_SECONDS=1 bilan ishga tushiring, shunda sender haqiqiy pochta serveridek sekin bo'ladi.
/// Qayta ishga tushirishdan oldin bazani tozalang (bronlar bir xil kechalarga to'qnashmasin):
///   docker compose exec db psql -U hotel -d hotel -c "DELETE FROM reservations WHERE check_in >= '2026-12-01'"
library;

import 'dart:convert';
import 'dart:io';

const base = 'http://localhost:5080';
const burst = 30;

Future<(int, Duration)> book(HttpClient client, int night, String room) async {
  final body = {
    'guestName': 'Guest$night$room',
    'guestEmail': 'guest$night$room@example.com',
    'room': room,
    'checkIn': '2026-12-${night.toString().padLeft(2, '0')}',
    'checkOut': '2026-12-${(night + 1).toString().padLeft(2, '0')}',
  };
  final watch = Stopwatch()..start();
  final request = await client.postUrl(Uri.parse('$base/reservations'));
  request.headers.contentType = ContentType.json;
  request.write(jsonEncode(body));
  final response = await request.close();
  await response.drain<void>();
  return (response.statusCode, watch.elapsed);
}

Future<void> main() async {
  final client = HttpClient();
  print('Sending $burst bookings, one after another...\n');
  var accepted = 0, rejected = 0;
  var slowest = Duration.zero;
  final total = Stopwatch()..start();
  for (var index = 0; index < burst; index++) {
    final night = 1 + index ~/ 2;
    final room = index.isEven ? 'R7' : 'R8';
    final (status, took) = await book(client, night, room);
    if (took > slowest) slowest = took;
    status == 201 ? accepted++ : rejected++;
  }
  total.stop();

  print('Accepted: $accepted');
  print('Rejected: $rejected');
  print(slowest < const Duration(seconds: 1)
      ? 'Slowest booking: ${slowest.inMilliseconds} ms'
      : 'Slowest booking: ${(slowest.inMilliseconds / 1000).toStringAsFixed(2)} s');
  print('Total: ${(total.elapsedMilliseconds / 1000).toStringAsFixed(1)} s\n');

  final stats = await (await client.getUrl(Uri.parse('$base/stats'))).close();
  print('GET /stats');
  print(await stats.transform(utf8.decoder).join());
  client.close();
}
