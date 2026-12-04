/// HTTP API: uchta endpoint HTTP so'rovlarini BookingService chaqiruvlariga aylantiradi va qaytaradi,
/// GET /stats esa qidiruv qancha turishini ko'rsatadi.
///
/// U to'rtta modul tashqarisida turadi va faqat ularning ochiq kontraktlarini ishlatadi.
/// Qaysi store ishlatilishini wiring (bin/main.dart) hal qiladi, unitOfWork orqali.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:hotel_booking/api/availability_cache.dart';
import 'package:hotel_booking/api/reads.dart';
import 'package:hotel_booking/api/stats.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

/// Bitta so'rovning ishi: `unitOfWork((service, keys) => ...)` endpointga BookingService va
/// idempotency kalitlari omborini beradi. P11: ikkalasi BITTA tranzaksiyada; ish xatosiz tugasa
/// commit, xato tashlansa rollback. Rad etilgan bron o'z kalitini o'zi bo'shatadi.
typedef UnitOfWork = Future<T> Function<T>(
    Future<T> Function(BookingService service, IdempotencyStore keys) work);

const _fields = ['guestName', 'guestEmail', 'room', 'checkIn', 'checkOut'];
const _bodyDetail =
    'The body must be JSON with guestName, guestEmail, room, checkIn and checkOut.';
const _dateDetail = 'checkIn and checkOut must be dates such as 2026-11-12.';

/// Problem details (RFC 9457): har bir xato bir xil uchta kalitga ega.
Response problem(int status, String title, String detail) => Response(
      status,
      body: jsonEncode({'title': title, 'status': status, 'detail': detail}),
      headers: {'content-type': 'application/problem+json'},
    );

Response _json(int status, Object body) => Response(
      status,
      body: jsonEncode(body),
      headers: {'content-type': 'application/json'},
    );

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Aynan 2026-11-12 ko'rinishidagi sana, aks holda null (2026-02-30 ham rad etiladi).
DateTime? parseDate(Object? text) {
  if (text is! String || !RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(text)) {
    return null;
  }
  final parts = text.split('-').map(int.parse).toList();
  final date = DateTime(parts[0], parts[1], parts[2]);
  if (date.year != parts[0] || date.month != parts[1] || date.day != parts[2]) {
    return null;
  }
  return date;
}

/// Saganing javobini HTTP status va JSON tanaga aylantiradi (L04).
Response toHttp(SagaAnswer answer) {
  switch (answer.outcome) {
    case SagaOutcome.booked:
      // Tasdiq bronning o'zi bilan bir commit da outbox qatori: u alohida yiqila olmaydi.
      return _json(201, {
        'id': answer.reservationId,
        'status': 'Confirmed',
        'notificationFailed': false,
      });
    case SagaOutcome.depositDeclined:
      return problem(402, 'DepositDeclined',
          'The card company declined the deposit for this stay. Nothing was taken.');
    case SagaOutcome.roomWithdrawn:
      return problem(
          409,
          'RoomWithdrawn',
          'The room went out of service before the booking could be confirmed. '
              'Any deposit taken is being refunded.');
    case SagaOutcome.depositUnconfirmed:
      return problem(
          503,
          'DepositUnconfirmed',
          'The card company did not answer, so nothing was booked. '
              'Any deposit it took will be refunded.');
    case null:
      break;
  }
  if (answer.inProgress) {
    return problem(409, 'BookingInProgress',
            'This booking is still being made. Send the same request again in a moment.')
        .change(headers: {'retry-after': '1'});
  }
  if (answer.keyReused) {
    return problem(422, 'IdempotencyKeyReused',
        'This key was used for a different request.');
  }
  if (answer.refused == 'InvalidParty') {
    return problem(400, 'InvalidParty',
        'adults must be at least 1, children at least 0, and 12 guests at most.');
  }
  if (answer.refused == 'Unavailable') {
    return problem(409, 'Unavailable',
        'The room is booked, or out of service, for at least one night of this stay.');
  }
  return problem(400, 'InvalidDates', 'checkOut must be after checkIn.');
}

/// Response.context kaliti: bu non-2xx javob uchun ham tranzaksiya commit qilinadi (to'qnashuv saqlanishi kerak).
const commitAnyway = 'commitAnyway';

const specialRequestLimit = 200;

/// Bron qilgan mehmon va uning guruhi: GET javoblari uchun.
Map<String, Object?> _guestJson(Reservation found) => {
      'guestName': found.guest.name,
      'guestEmail': found.guest.email,
      'guestPhone': found.guest.phone,
      'adults': found.party.adults,
      'children': found.party.children,
      'nights': found.stay.nights,
      'deposit': depositPerNight * found.stay.nights,
    };

/// Katalogdagi xona sig'imi; katalog bo'lmasa (testlar, demo) null: tekshiruv o'tkazib yuboriladi.
Future<int?> _capacityOf(
    Future<List<HotelInfo>> Function() catalog, String number) async {
  for (final hotel in await catalog()) {
    for (final room in hotel.rooms) {
      if (room.number == number) return room.capacity;
    }
  }
  return null;
}
const _maxCounter = 1000000;
const _editDetail =
    'The body must be JSON with specialRequest (text of 1 to 200 characters, or null) and basedOn '
    '(an object of whole-number counters, one per machine).';

/// Maxsus so'rov tahririning javobi (Step 5).
Response editToHttp(SpecialRequestEdit edit, String reservationId) {
  switch (edit.outcome) {
    case 'Applied':
      return _json(200, {
        'id': reservationId,
        'specialRequest': edit.text,
        'version': edit.version,
      });
    case 'Stale':
      return problem(409, 'VersionStale',
          "Your copy is older than the reservation's: read it again, then make your change.");
    case 'Clash':
      // 409, lekin clashes qatori SAQLANISHI kerak: unit of work shu belgi bo'lsa non-2xx javobda ham commit qiladi.
      return problem(409, 'EditClash',
              "This change and the reservation's were made without seeing each other. "
                  'Both are kept; the front desk will decide.')
          .change(context: {commitAnyway: true});
    case 'Ahead':
      return problem(400, 'InvalidRequest',
          "basedOn counts changes on machine A that machine A never made.");
    default:
      return problem(404, 'NotFound',
          'There is no confirmed reservation $reservationId.');
  }
}

/// (matn, basedOn) yoki tana shunday bo'lmasa null.
(String?, Map<String, int>)? parseEdit(Object? body) {
  if (body is! Map || !body.containsKey('specialRequest') || !body.containsKey('basedOn')) {
    return null;
  }
  final text = body['specialRequest'];
  final basedOn = body['basedOn'];
  // null "hech narsa" demakning yagona yo'li: bo'sh matn rad etiladi.
  if (text != null &&
      (text is! String || text.isEmpty || text.length > specialRequestLimit)) {
    return null;
  }
  if (basedOn is! Map) return null;
  final counters = <String, int>{};
  for (final entry in basedOn.entries) {
    final count = entry.value;
    if (entry.key is! String || count is! int || count < 0 || count > _maxCounter) {
      return null;
    }
    counters[entry.key as String] = count;
  }
  return (text as String?, counters);
}

Handler createApp(
    List<Room> rooms, UnitOfWork unitOfWork, Stats stats, AvailabilityCache cache,
    {required BookingSaga saga,
    Future<List<HotelInfo>> Function()? catalog,
    Future<List<RestaurantInfo>> Function()? restaurants,
    Future<Map<String, RoomActivity>> Function()? activity,
    String contractPath = 'docs/openapi.yaml',
    ReadWork? reads,
    ReadYourWrites? ownWrites}) {
  final router = Router();

  // P12: o'qishlar qayerga borishini `reads` hal qiladi. Berilmasa (P11 gacha bo'lgan testlar) hamma
  // narsa bitta bazada, ya'ni hech qachon orqada qolmaydigan replica.
  final ReadWork readOn = reads ??
      <T>(ReadFrom wanted, Future<T> Function(BookingService) work) async =>
          ReadAnswer<T>(await unitOfWork<T>((service, _) => work(service)),
              ReadFrom.primary);
  final router_ = ownWrites ??
      ReadYourWrites(DateTime.now, const Duration(seconds: 5));

  // docs/openapi.yaml — shartnoma; uni o'zimiz tarqatamiz.
  router.get('/openapi.yaml', (Request request) async {
    return Response.ok(await File(contractPath).readAsString(),
        headers: {'content-type': 'application/yaml'});
  });

  router.get(
      '/stats',
      (Request request) => _json(200, stats.asMap()));

  // Sotuv katalogi: mehmonxonalar, xonalar, restoranlar va bron faolligi.
  final loadCatalog = catalog ?? () async => const <HotelInfo>[];
  final loadRestaurants = restaurants ?? () async => const <RestaurantInfo>[];
  final loadActivity = activity ?? () async => const <String, RoomActivity>{};

  Future<Map<String, Object?>> hotelJson(HotelInfo hotel, Map<String, RoomActivity> byRoom) async {
    final json = hotel.toJson();
    var occupied = 0, bookings = 0;
    DateTime? last;
    final rooms = <Map<String, Object?>>[];
    for (final room in hotel.rooms) {
      final seen = byRoom[room.number] ?? const RoomActivity();
      if (seen.occupiedTonight) occupied++;
      bookings += seen.bookings24h;
      final at = seen.lastBookedAt;
      if (at != null && (last == null || at.isAfter(last))) last = at;
      rooms.add({...room.toJson(), 'occupiedTonight': seen.occupiedTonight});
    }
    return {
      ...json,
      'rooms': rooms,
      'occupiedTonight': occupied,
      'bookings24h': bookings,
      'lastBookedAt': last?.toUtc().toIso8601String(),
    };
  }

  router.get('/hotels', (Request request) async {
    final query = request.url.queryParameters;
    final region = query['region'] ?? '';
    final category = query['category'] ?? '';
    final byRoom = await loadActivity();
    return _json(200, {
      'hotels': [
        for (final hotel in await loadCatalog())
          if ((region.isEmpty || hotel.region == region) &&
              (category.isEmpty || hotel.category == category))
            await hotelJson(hotel, byRoom),
      ],
    });
  });

  router.get('/hotels/<id>', (Request request, String id) async {
    for (final hotel in await loadCatalog()) {
      if (hotel.id == id) return _json(200, await hotelJson(hotel, await loadActivity()));
    }
    return problem(404, 'NotFound', 'There is no hotel $id.');
  });

  router.get('/restaurants', (Request request) async {
    final region = request.url.queryParameters['region'] ?? '';
    return _json(200, {
      'restaurants': [
        for (final restaurant in await loadRestaurants())
          if (region.isEmpty || restaurant.region == region) restaurant.toJson(),
      ],
    });
  });

  router.get('/rooms/availability', (Request request) async {
    final query = request.url.queryParameters;
    final checkInText = query['checkIn'] ?? '';
    final checkOutText = query['checkOut'] ?? '';
    final limitText = query['limit'] ?? '20';
    final after = query['after'] ?? '';

    final checkIn = parseDate(checkInText);
    final checkOut = parseDate(checkOutText);
    if (checkIn == null || checkOut == null) {
      return problem(400, 'InvalidDates', _dateDetail);
    }
    final stay = DateRange(checkIn, checkOut);
    if (!stay.isValid()) {
      return problem(400, 'InvalidDates', 'checkOut must be after checkIn.');
    }
    final limit = int.tryParse(limitText);
    if (!RegExp(r'^[0-9]{1,3}$').hasMatch(limitText) ||
        limit == null ||
        limit < 1 ||
        limit > 100) {
      return problem(
          400, 'InvalidRequest', 'limit must be a whole number from 1 to 100.');
    }

    stats.add('searches');
    // Cache-aside (L04): avval Redis; faqat miss bo'lsa PostgreSQL'dan so'raymiz va nusxa saqlaymiz.
    final key = await cache.key(checkInText, checkOutText);
    final cached = await cache.get(key);
    final List<Room> free;
    ReadFrom? readFrom; // Redis javob bersa null: sarlavha yo'q
    if (cached != null) {
      stats.add('cacheHits');
      final numbers = cached.split(',');
      free = rooms.where((room) => numbers.contains(room.number)).toList();
    } else {
      stats.add('cacheMisses');
      final answer = await readOn<List<Room>>(
          router_.choose(request), (service) => service.findFreeRooms(stay));
      free = answer.result;
      readFrom = answer.readFrom;
      final numbers = free.map((room) => room.number).toList()..sort();
      await cache.set(key, numbers.join(','));
    }
    // Kursor bo'yicha sahifalash (L04): mijoz oxirgi ko'rgan xonadan keyingilar, matn tartibida.
    final rest = free.where((room) => room.number.compareTo(after) > 0).toList()
      ..sort((a, b) => a.number.compareTo(b.number));
    final page = rest.take(limit).toList();
    final page_ = _json(200, {
      'checkIn': checkInText,
      'checkOut': checkOutText,
      'rooms': [
        for (final room in page) {'number': room.number, 'type': room.type},
      ],
      'next': rest.length > page.length ? page.last.number : null,
    });
    return readFrom == null
        ? page_
        : page_.change(headers: {readFromHeader: readFrom.name});
  });

  // P12: bitta bron: mehmonning "bronim" sahifasi. Replica dan o'qiydi, faqat hozir yozgan mehmon
  // bundan mustasno: u primary dan o'qiydi, unda uning broni aniq bor.
  // Mehmonning hamma bronlari: GET /reservations?email=maya@example.com
  router.get('/reservations', (Request request) async {
    final email = (request.url.queryParameters['email'] ?? '').trim();
    if (!email.contains('@')) {
      return problem(400, 'InvalidRequest', 'Send ?email= with the address the booking was made with.');
    }
    final answer = await readOn<List<Reservation>>(
        router_.choose(request), (service) => service.reservationsOf(email));
    return _json(200, {
      'reservations': [
        for (final found in answer.result)
          {
            'id': found.id,
            'room': found.room.number,
            'checkIn': _day(found.stay.checkIn),
            'checkOut': _day(found.stay.checkOut),
            'status': found.status.label,
            'specialRequest': found.specialRequest,
            ..._guestJson(found),
          },
      ],
    }).change(headers: {readFromHeader: answer.readFrom.name});
  });

  router.get('/reservations/<id>', (Request request, String id) async {
    final answer = await readOn<Reservation?>(
        router_.choose(request), (service) => service.findReservation(id));
    final found = answer.result;
    final response = found == null
        ? problem(404, 'NotFound', 'There is no reservation $id.')
        : _json(200, {
            'id': found.id,
            'room': found.room.number,
            'checkIn': _day(found.stay.checkIn),
            'checkOut': _day(found.stay.checkOut),
            'status': found.status.label,
            'specialRequest': found.specialRequest,
            'version': found.version,
            ..._guestJson(found),
          });
    return response.change(headers: {readFromHeader: answer.readFrom.name});
  });

  router.post('/reservations', (Request request) async {
    final contentType = request.headers['content-type'] ?? '';
    Object? decoded;
    if (contentType.contains('application/json')) {
      try {
        decoded = jsonDecode(await request.readAsString());
      } on FormatException {
        decoded = null;
      }
    }
    final body = decoded;
    if (body is! Map ||
        !_fields.every((f) => body[f] is String && (body[f] as String).isNotEmpty)) {
      return problem(400, 'InvalidRequest', _bodyDetail);
    }
    final checkIn = parseDate(body['checkIn']);
    final checkOut = parseDate(body['checkOut']);
    if (checkIn == null || checkOut == null) {
      return problem(400, 'InvalidDates', _dateDetail);
    }
    final roomNumber = body['room'] as String;
    final room = rooms.cast<Room?>().firstWhere(
        (candidate) => candidate!.number == roomNumber,
        orElse: () => null);
    if (room == null) {
      return problem(400, 'UnknownRoom', 'There is no room $roomNumber.');
    }

    final phone = body['guestPhone'];
    final adults = body['adults'] ?? 1;
    final children = body['children'] ?? 0;
    if ((phone != null && (phone is! String || phone.length > 30)) ||
        adults is! int ||
        children is! int) {
      return problem(400, 'InvalidRequest', _bodyDetail);
    }
    final party = Party(adults: adults, children: children);
    if (!party.isValid) {
      return problem(400, 'InvalidParty',
          'adults must be at least 1, children at least 0, and 12 guests at most.');
    }
    final capacity = await _capacityOf(loadCatalog, room.number);
    if (capacity != null && party.size > capacity) {
      return problem(400, 'TooManyGuests',
          'Room ${room.number} sleeps $capacity; this stay is for ${party.size}.');
    }

    final guest = Guest(body['guestName'] as String,
        (body['guestEmail'] as String).trim().toLowerCase(),
        phone: phone is String && phone.trim().isNotEmpty ? phone.trim() : null);
    final stay = DateRange(checkIn, checkOut);

    // P11: Idempotency-Key sarlavhasi bo'lmasa, xuddi P10 dagidek ishlaydi (orqaga mos).
    final key = request.headers['idempotency-key'];
    final requestHash = md5
        .convert(utf8.encode([
          ..._fields.map((f) => body[f] as String),
          '${guest.phone}',
          '$adults',
          '$children',
        ].join('|')))
        .toString();

    // P12c: bron saga: ushlash, olish, tasdiqlash: uchta commit. Idempotency-Key bo'lmasa xuddi shunday ishlaydi.
    final booking = await saga.book(guest, room, stay,
        key: key, requestHash: requestHash, party: party);
    final answer = toHttp(booking);
    if (answer.statusCode == 201) {
      return router_.remember(answer); // P12: uning keyingi o'qishlari bir muddat primary ga boradi
    }
    return answer;
  });

  // P12c Step 5: mehmonning maxsus so'rovi, u asoslangan versiya bilan.
  router.put('/reservations/<id>/special-request', (Request request, String id) async {
    Object? decoded;
    try {
      decoded = jsonDecode(await request.readAsString());
    } on FormatException {
      decoded = null;
    }
    final edit = parseEdit(decoded);
    if (edit == null) return problem(400, 'InvalidRequest', _editDetail);
    final (text, basedOn) = edit;
    final answer = await unitOfWork<Response>((service, _) async =>
        editToHttp(await service.editSpecialRequest(id, text, basedOn), id));
    if (answer.statusCode == 200) {
      return router_.remember(answer); // P12: uning keyingi o'qishi yangi versiyani ko'rsin, replica ning eskisini emas
    }
    return answer;
  });

  router.delete('/reservations/<id>', (Request request, String id) async {
    final cancelled =
        await unitOfWork<bool>((service, _) => service.cancel(id));
    if (!cancelled) {
      return problem(404, 'NotFound', 'There is no confirmed reservation $id.');
    }
    await cache.invalidate(); // unit of work'dan keyin: bekor qilish PostgreSQL'da saqlangan
    return router_.remember(Response(204)); // bekor qilish ham yozuv
  });

  return router.call;
}
