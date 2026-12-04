/// Bir xil xona va bir xil tunlar uchun ikkita POST /reservations ni bir vaqtda yuboradi va
/// har biri nima olganini hamda xonada nechta Confirmed bron qolganini chiqaradi.
///
/// dart run tool/race_http.dart                          ikkala so'rov http://localhost:5080 ga
/// dart run tool/race_http.dart http://localhost:5081    Omar ning so'rovi ikkinchi nusxaga
///
/// Avval ilovani HOTEL_SLOW_STEP=1 bilan ishga tushiring, aks holda tekshirish va saqlash
/// orasidagi oraliq juda tor va poyga faqat ba'zan ko'rinadi.
/// Mayaning so'rovi birinchi, Omarniki 500 ms keyin ketadi: ikkalasi ham oraliqqa tushadi va
/// natija har safar bir xil. Xato shu kechikishdan emas, tekshirish va saqlash ikki alohida
/// bayon bo'lganidan kelib chiqadi. Isinish so'rovi (GET /stats) birinchi so'rovning sekinligini yo'qotadi.
library;

import 'dart:convert';
import 'dart:io';

const mayaBody = {
  'guestName': 'Maya',
  'guestEmail': 'maya@example.com',
  'room': 'R7',
  'checkIn': '2026-11-12',
  'checkOut': '2026-11-14',
};
final omarBody = {
  ...mayaBody,
  'guestName': 'Omar',
  'guestEmail': 'omar@example.com',
};
const reasons = {201: '201 Created', 409: '409 Conflict', 400: '400 Bad Request'};

Future<String> book(HttpClient client, String base, Map<String, Object?> body) async {
  final request = await client.postUrl(Uri.parse('$base/reservations'));
  request.headers.contentType = ContentType.json;
  request.write(jsonEncode(body));
  final response = await request.close();
  final text = await response.transform(utf8.decoder).join();
  return '${reasons[response.statusCode] ?? response.statusCode} $text';
}

Future<void> main(List<String> args) async {
  const mayaBase = 'http://localhost:5080';
  final omarBase = args.isNotEmpty ? args.first : mayaBase;
  final client = HttpClient();

  // Isinish: yangi ishga tushgan ilovaning birinchi so'rovi doim eng sekini.
  final warm = await (await client.getUrl(Uri.parse('$mayaBase/stats'))).close();
  await warm.drain<void>();

  print('Two bookings for R7, 2026-11-12 to 2026-11-14, sent at the same moment.');
  if (omarBase != mayaBase) print('Maya -> $mayaBase   Omar -> $omarBase');
  print('');

  final maya = book(client, mayaBase, mayaBody);
  await Future<void>.delayed(const Duration(milliseconds: 500)); // Omar biroz keyin bosadi
  final omar = book(client, omarBase, omarBody);
  final answers = [await maya, await omar];

  print('Maya -> ${answers[0]}');
  print('Omar -> ${answers[1]}');
  print('');
  final accepted = answers.where((a) => a.startsWith('201')).length;
  print('Confirmed reservations for R7 on 12-14 Nov: $accepted');
  print(accepted > 1
      ? 'DOUBLE BOOKED: the room has two confirmed reservations for the same nights.'
      : 'CORRECT: one booking was accepted and one was refused.');
  client.close();
}
