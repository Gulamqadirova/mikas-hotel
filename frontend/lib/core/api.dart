import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:hotel_app/core/models.dart';
import 'package:http/http.dart' as http;

/// Android emulyatori kompyuterga `10.0.2.2` orqali chiqadi; qolgan hamma joyda `localhost`.
/// Boshqa manzil: `flutter run --dart-define=HOTEL_API=http://192.168.1.5:5080`.
String defaultBaseUrl() {
  const fromEnv = String.fromEnvironment('HOTEL_API');
  if (fromEnv.isNotEmpty) return fromEnv;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:5080';
  }
  return 'http://localhost:5080';
}

/// Serverning problem details (RFC 9457) javobi. Mehmonga [messageKey] tarjimasi ko'rsatiladi.
class ApiException implements Exception {
  final int status;
  final String title;
  final String detail;

  const ApiException(this.status, this.title, this.detail);

  static const _known = {
    'Unavailable', 'DepositDeclined', 'RoomWithdrawn', 'DepositUnconfirmed', 'BookingInProgress',
    'InvalidDates', 'TooManyGuests', 'InvalidParty', 'IdempotencyKeyReused', 'VersionStale',
    'EditClash', 'NotFound', 'Network',
  };

  String get messageKey => _known.contains(title)
      ? 'err.$title'
      : (status >= 500 ? 'err.server' : 'err.request');

  @override
  String toString() => 'ApiException($status $title)';
}

String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Bron uchun yuboriladigan ma'lumot.
class BookingRequest {
  final String guestName;
  final String guestEmail;
  final String? guestPhone;
  final String room;
  final DateTime checkIn;
  final DateTime checkOut;
  final int adults;
  final int children;

  const BookingRequest({
    required this.guestName,
    required this.guestEmail,
    required this.room,
    required this.checkIn,
    required this.checkOut,
    this.guestPhone,
    this.adults = 1,
    this.children = 0,
  });

  Map<String, Object?> toJson() => {
        'guestName': guestName,
        'guestEmail': guestEmail,
        if (guestPhone != null && guestPhone!.isNotEmpty) 'guestPhone': guestPhone,
        'room': room,
        'checkIn': isoDay(checkIn),
        'checkOut': isoDay(checkOut),
        'adults': adults,
        'children': children,
      };
}

/// Idempotency-Key: bitta bron niyati uchun bir marta yasaladi va har urinishda o'zgarishsiz yuboriladi.
String newIdempotencyKey([Random? random]) {
  final r = random ?? Random.secure();
  return 'k-${List.generate(12, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class HotelApi {
  final String baseUrl;
  final http.Client _client;
  final Duration retryEvery;

  HotelApi(this.baseUrl, {http.Client? client, this.retryEvery = const Duration(seconds: 1)})
      : _client = client ?? http.Client();

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ApiException(0, 'Network', 'timeout');
    } on http.ClientException catch (error) {
      throw ApiException(0, 'Network', error.message);
    }
  }

  Never _fail(http.Response response) {
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      body = null;
    }
    if (body is Map) {
      throw ApiException(response.statusCode, body['title'] as String? ?? 'Error',
          body['detail'] as String? ?? '');
    }
    throw ApiException(response.statusCode, 'Error', response.reasonPhrase ?? '');
  }

  Map<String, dynamic> _json(http.Response response) =>
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

  /// Mehmonxonalar (bron faolligi bilan) va restoranlar. Har chaqiruvda yangisi: "bugun band" o'zgarib turadi.
  Future<Catalog> catalog() async {
    final responses = await Future.wait([
      _send(() => _client.get(_uri('/hotels'))),
      _send(() => _client.get(_uri('/restaurants'))),
    ]);
    for (final response in responses) {
      if (response.statusCode != 200) _fail(response);
    }
    return Catalog(
      [for (final hotel in _json(responses[0])['hotels'] as List) Hotel.fromJson(hotel as Map<String, dynamic>)],
      [
        for (final restaurant in _json(responses[1])['restaurants'] as List)
          Restaurant.fromJson(restaurant as Map<String, dynamic>),
      ],
    );
  }

  /// Shu sanalarda bo'sh xonalar raqamlari (kursor bo'yicha hamma sahifalar).
  Future<Set<String>> availableRooms(DateTime checkIn, DateTime checkOut) async {
    final rooms = <String>{};
    var after = '';
    while (true) {
      final response = await _send(() => _client.get(_uri('/rooms/availability', {
            'checkIn': isoDay(checkIn),
            'checkOut': isoDay(checkOut),
            'limit': '100',
            if (after.isNotEmpty) 'after': after,
          })));
      if (response.statusCode != 200) _fail(response);
      final body = _json(response);
      for (final room in body['rooms'] as List) {
        rooms.add((room as Map)['number'] as String);
      }
      final next = body['next'] as String?;
      if (next == null) return rooms;
      after = next;
    }
  }

  /// Bron qiladi va bron raqamini qaytaradi. 409 BookingInProgress da xuddi shu kalit bilan qayta yuboradi.
  Future<String> book(BookingRequest request,
      {required String idempotencyKey, int attempts = 6}) async {
    final body = jsonEncode(request.toJson());
    for (var attempt = 1;; attempt++) {
      final response = await _send(() => _client.post(_uri('/reservations'),
          headers: {'content-type': 'application/json', 'idempotency-key': idempotencyKey},
          body: body));
      if (response.statusCode == 201) return _json(response)['id'] as String;
      final inProgress =
          response.statusCode == 409 && response.body.contains('BookingInProgress');
      if (!inProgress || attempt >= attempts) _fail(response);
      await Future<void>.delayed(retryEvery);
    }
  }

  Future<Reservation> reservation(String id) async {
    final response =
        await _send(() => _client.get(_uri('/reservations/${Uri.encodeComponent(id)}')));
    if (response.statusCode != 200) _fail(response);
    return Reservation.fromJson(_json(response));
  }

  Future<List<Reservation>> reservationsOf(String email) async {
    final response =
        await _send(() => _client.get(_uri('/reservations', {'email': email.trim()})));
    if (response.statusCode != 200) _fail(response);
    return [
      for (final item in _json(response)['reservations'] as List)
        Reservation.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<void> cancel(String id) async {
    final response =
        await _send(() => _client.delete(_uri('/reservations/${Uri.encodeComponent(id)}')));
    if (response.statusCode != 204) _fail(response);
  }

  /// Maxsus so'rov, mehmon o'qigan versiyaga asoslanib. `null` matn "hech narsa" degani.
  Future<void> editSpecialRequest(String id, String? text, Map<String, int> basedOn) async {
    final response = await _send(() => _client.put(
        _uri('/reservations/${Uri.encodeComponent(id)}/special-request'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'specialRequest': text, 'basedOn': basedOn})));
    if (response.statusCode != 200) _fail(response);
  }
}
