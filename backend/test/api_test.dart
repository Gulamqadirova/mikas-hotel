// P07+P08: oltita API testi. HTTP so'rov yuboriladi, HTTP javob olinadi; bronlar ro'yxatda,
// cache esa lug'atda (Redis kerak emas). Server ham, baza ham kerak emas.
import 'dart:convert';

import 'package:hotel_booking/api/api.dart';
import 'package:hotel_booking/api/availability_cache.dart';
import 'package:hotel_booking/api/reads.dart';
import 'package:hotel_booking/api/stats.dart';
import 'package:hotel_booking/notifications/src/senders.dart';
import 'package:hotel_booking/payments/payments.dart';
import 'package:hotel_booking/payments/src/in_memory_card_company.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/reservations/src/in_memory_idempotency_store.dart';
import 'package:hotel_booking/reservations/src/in_memory_reservation_store.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

const r7 = Room('R7', 'Standard');

/// Testlar uchun katalog: R7 ikki kishilik, R8 uch kishilik.
const testCatalog = [
  HotelInfo(
    id: 'h1',
    name: 'Mikas Hotel Test',
    region: 'tashkent',
    city: 'tashkent',
    category: 'city',
    address: 'Test street 1',
    stars: 5,
    rating: 9.1,
    reviews: 10,
    description: {'uz': 'Test', 'en': 'Test'},
    latitude: 41.31,
    longitude: 69.28,
    rooms: [
      RoomDetails(number: 'R7', type: 'Standard', hotelId: 'h1', pricePerNight: 150, capacity: 2,
          beds: 'double', sizeM2: 26),
      RoomDetails(number: 'R8', type: 'Deluxe', hotelId: 'h1', pricePerNight: 210, capacity: 3,
          beds: 'king', sizeM2: 34),
    ],
  ),
];

const testRestaurants = [
  RestaurantInfo(
    id: 'r1',
    name: 'Mikas Plov House',
    region: 'tashkent',
    city: 'tashkent',
    cuisine: 'uzbek',
    priceLevel: 2,
    rating: 9.0,
    reviews: 5,
    address: 'Test street 2',
    openingHours: '08:00-23:00',
    image: '',
    latitude: 41.3,
    longitude: 69.2,
  ),
];
const r8 = Room('R8', 'Deluxe');
const search = '/rooms/availability?checkIn=2026-11-12&checkOut=2026-11-14';
const bothFree = '{"checkIn":"2026-11-12","checkOut":"2026-11-14","rooms":'
    '[{"number":"R7","type":"Standard"},{"number":"R8","type":"Deluxe"}],"next":null}';
const onlyR8 =
    '{"checkIn":"2026-11-12","checkOut":"2026-11-14","rooms":[{"number":"R8","type":"Deluxe"}],"next":null}';
const maya = {
  'guestName': 'Maya',
  'guestEmail': 'maya@example.com',
  'room': 'R7',
  'checkIn': '2026-11-12',
  'checkOut': '2026-11-14',
};
const omar = {
  'guestName': 'Omar',
  'guestEmail': 'omar@example.com',
  'room': 'R7',
  'checkIn': '2026-11-13',
  'checkOut': '2026-11-15',
};

/// Redis'ning uchta buyrug'i lug'atda. Testlar bir soniyada tugaydi, shuning uchun 30 s TTL tugamaydi.
class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> get(String key) async => _values[key];

  @override
  Future<void> set(String key, String value, int ttlSeconds) async =>
      _values[key] = value;

  @override
  Future<void> increment(String key) async =>
      _values[key] = '${int.parse(_values[key] ?? '0') + 1}';
}

/// Xotiradagi store va cache bilan veb ilova; so'rovlar tarmoqsiz to'g'ridan-to'g'ri handler'ga beriladi.
///
/// P12: [replicaIsBehind] ilovaga hech qachon yozuv olmaydigan replica beradi, ya'ni replay to'xtatilgan
/// replica (Step 3 haqiqiysini shunday to'xtatadi). Aks holda replica primary ning o'z store'i.
///
/// P12c: bron saga; [card] karta kompaniyasi o'rnida, [afterCharge] qulash kaliti o'rnida.
class TestApp {
  final Handler handler;
  final InMemoryReservationStore store;
  final InMemoryCardCompany card;
  final InMemoryFrontDesk desk;
  final InMemorySagaLog runs;

  TestApp(this.handler, this.store, this.card, this.desk, this.runs);
}

TestApp newApp(
    {bool replicaIsBehind = false,
    DateTime Function()? clock,
    InMemoryCardCompany? card,
    void Function(String)? afterCharge}) {
  final stats = Stats();
  final primaryStore = InMemoryReservationStore();
  final replicaStore =
      replicaIsBehind ? InMemoryReservationStore() : primaryStore;
  final desk = InMemoryFrontDesk();
  final companyCard = card ?? InMemoryCardCompany();
  final service = BookingService([r7, r8],
      CountingReservationStore(primaryStore, stats), EmailNotificationSender(),
      frontDesk: desk);
  // P11: bitta kalit ombori butun test uchun, jadval butun ishga tushirish uchun bitta bo'lgani kabi.
  final keys = InMemoryIdempotencyStore();
  final runs = InMemorySagaLog();
  final cache = AvailabilityCache(InMemoryKeyValueStore());
  Future<T> unitOfWork<T>(
          Future<T> Function(BookingService, IdempotencyStore) work) =>
      work(service, keys);
  Future<T> hotel<T>(Future<T> Function(HotelWork) work) =>
      work(HotelWork(service, keys, runs));
  final saga = BookingSaga(hotel, companyCard,
      afterCharge: afterCharge, roomsChanged: cache.invalidate);

  // Ro'yxat doim javob beradi, shuning uchun so'ralgan baza javob bergan bazadir.
  Future<ReadAnswer<T>> reads<T>(
      ReadFrom wanted, Future<T> Function(BookingService) work) async {
    final source = wanted == ReadFrom.primary ? primaryStore : replicaStore;
    final result = await work(BookingService([r7, r8],
        CountingReservationStore(source, stats), EmailNotificationSender()));
    return ReadAnswer(result, wanted);
  }

  final handler = createApp([r7, r8], unitOfWork, stats, cache,
      saga: saga,
      catalog: () async => testCatalog,
      restaurants: () async => testRestaurants,
      activity: () async => primaryStore.byRoom(DateTime.now()),
      reads: reads,
      ownWrites: ReadYourWrites(
          clock ?? DateTime.now, const Duration(seconds: 5)));
  return TestApp(handler, primaryStore, companyCard, desk, runs);
}

Handler newHandler(
        {bool replicaIsBehind = false,
        DateTime Function()? clock,
        InMemoryCardCompany? card}) =>
    newApp(replicaIsBehind: replicaIsBehind, clock: clock, card: card).handler;

class CrashForTest implements Exception {
  final String request;
  CrashForTest(this.request);
}

Future<Response> put(Handler handler, String path, Object body) async =>
    await handler(Request('PUT', Uri.parse('http://localhost$path'),
        body: jsonEncode(body), headers: {'content-type': 'application/json'}));

/// Qo'lda suriladigan soat, read-your-writes oynasi uchun.
class TestClock {
  DateTime now = DateTime.utc(2026, 11, 12, 9);
  DateTime call() => now;
}

/// Oldingi javob qoldirgan cookie ni qaytarib yuboradigan GET, brauzer kabi.
Future<Response> read(Handler handler, String path, {Response? after}) async {
  final cookie = after?.headers['set-cookie']?.split(';').first;
  return await handler(Request('GET', Uri.parse('http://localhost$path'),
      headers: cookie == null ? {} : {'cookie': cookie}));
}

String? answeredBy(Response response) => response.headers[readFromHeader];

Future<Response> get(Handler handler, String path) async =>
    await handler(Request('GET', Uri.parse('http://localhost$path')));

Future<Response> post(Handler handler, Map<String, Object> body) async =>
    await handler(Request('POST', Uri.parse('http://localhost/reservations'),
        body: jsonEncode(body), headers: {'content-type': 'application/json'}));

Future<Response> postWithKey(
        Handler handler, String key, Map<String, String> body) async =>
    await handler(Request('POST', Uri.parse('http://localhost/reservations'),
        body: jsonEncode(body),
        headers: {
          'content-type': 'application/json',
          'idempotency-key': key,
        }));

Future<Response> delete(Handler handler, String path) async =>
    await handler(Request('DELETE', Uri.parse('http://localhost$path')));

void main() {
  test('search answers 200 with the free rooms', () async {
    final response = await get(newHandler(), search);
    expect(response.statusCode, 200);
    expect(await response.readAsString(), bothFree);
  });

  test('booking answers 201 then 409 for a shared night', () async {
    final handler = newHandler();
    final first = await post(handler, maya);
    expect(first.statusCode, 201);
    expect(await first.readAsString(),
        '{"id":"R101","status":"Confirmed","notificationFailed":false}');
    final second = await post(handler, omar);
    expect(second.statusCode, 409);
    expect(jsonDecode(await second.readAsString())['title'], 'Unavailable');
  });

  test('wrong dates answer 400 with problem details', () async {
    final response = await post(newHandler(), {
      ...omar,
      'room': 'R8',
      'checkIn': '2026-11-15',
      'checkOut': '2026-11-15',
    });
    expect(response.statusCode, 400);
    expect(response.headers['content-type'], startsWith('application/problem+json'));
    expect(await response.readAsString(),
        '{"title":"InvalidDates","status":400,"detail":"checkOut must be after checkIn."}');
  });

  test('cancel answers 204 then 404', () async {
    final handler = newHandler();
    await post(handler, maya);
    expect((await delete(handler, '/reservations/R101')).statusCode, 204);
    final second = await delete(handler, '/reservations/R101');
    expect(second.statusCode, 404);
    expect(jsonDecode(await second.readAsString())['title'], 'NotFound');
  });

  test('the second search is answered by the cache', () async {
    final handler = newHandler();
    final first = await (await get(handler, search)).readAsString();
    final second = await (await get(handler, search)).readAsString();
    expect(first, second);
    expect(await (await get(handler, '/stats')).readAsString(),
        '{"searches":2,"databaseQueries":2,"cacheHits":1,"cacheMisses":1}');
  });

  test('a booking and a cancel make the next search fresh', () async {
    final handler = newHandler();
    expect(await (await get(handler, search)).readAsString(), bothFree);
    expect((await post(handler, maya)).statusCode, 201);
    expect(await (await get(handler, search)).readAsString(), onlyR8);
    expect((await delete(handler, '/reservations/R101')).statusCode, 204);
    expect(await (await get(handler, search)).readAsString(), bothFree);
  });

  // ---------------------------------------------------------------- P11
  test('the same key twice makes one booking and returns the same id',
      () async {
    final handler = newHandler();

    final first = await postWithKey(handler, 'k-7f3a', maya);
    final retry = await postWithKey(handler, 'k-7f3a', maya);

    expect(first.statusCode, 201);
    expect(retry.statusCode, 201);
    expect(await retry.readAsString(), await first.readAsString());
    // Bitta bron: qidiruvda faqat R8 qoldi.
    expect(await (await get(handler, search)).readAsString(), onlyR8);
  });

  test('the same key with a different request is refused with 422', () async {
    final handler = newHandler();
    await postWithKey(handler, 'k-7f3a', maya);

    final reused = await postWithKey(handler, 'k-7f3a', {...maya, 'room': 'R8'});

    expect(reused.statusCode, 422);
    expect(jsonDecode(await reused.readAsString())['title'],
        'IdempotencyKeyReused');
  });

  test('two different keys make two bookings', () async {
    final handler = newHandler();
    final first = await postWithKey(handler, 'k-1', maya);
    final second = await postWithKey(handler, 'k-2', {...maya, 'room': 'R8'});

    expect(first.statusCode, 201);
    expect(second.statusCode, 201);
    expect(jsonDecode(await first.readAsString())['id'] !=
        jsonDecode(await second.readAsString())['id'], isTrue);
  });

  test('a request without Idempotency-Key behaves as in P10, and a refused booking frees its key',
      () async {
    final handler = newHandler();
    expect((await post(handler, maya)).statusCode, 201);
    expect((await post(handler, omar)).statusCode, 409);

    // Rad etilgan bron kalitini qoldirmaydi: keyingi urinish yana sinab ko'ra oladi.
    expect((await postWithKey(handler, 'k-9', omar)).statusCode, 409);
    expect((await postWithKey(handler, 'k-9', omar)).statusCode, 409);
  });

  // ---------------------------------------------------------------- P12
  test('a booking can be read back', () async {
    final handler = newHandler();
    await post(handler, maya);

    final page = await get(handler, '/reservations/R101');
    expect(page.statusCode, 200);
    expect(await page.readAsString(),
        '{"id":"R101","room":"R7","checkIn":"2026-11-12","checkOut":"2026-11-14","status":"Confirmed","specialRequest":null,"version":{},"guestName":"Maya","guestEmail":"maya@example.com","guestPhone":null,"adults":1,"children":0,"nights":2,"deposit":240}');
    expect((await get(handler, '/reservations/R999')).statusCode, 404);
  });

  test('a guest sees her own booking while the replica is behind', () async {
    final handler = newHandler(replicaIsBehind: true);
    final booked = await post(handler, maya);

    final page = await read(handler, '/reservations/R101', after: booked);

    expect(page.statusCode, 200,
        reason: 'Step 3 da bu 404: replica hali bronni olmagan');
    expect(answeredBy(page), 'primary');
  });

  test('someone who has not written reads the replica', () async {
    final handler = newHandler(replicaIsBehind: true);
    await post(handler, maya);

    // Cookie yo'q: Omar yoki noutbukdagi Maya. Replica javob beradi va haqiqatan orqada.
    final page = await read(handler, '/reservations/R101');

    expect(page.statusCode, 404);
    expect(answeredBy(page), 'replica');
  });

  test('her reads go back to the replica when the window ends', () async {
    final clock = TestClock();
    final handler = newHandler(replicaIsBehind: true, clock: clock.call);
    final booked = await post(handler, maya);

    clock.now = clock.now.add(const Duration(milliseconds: 4900));
    expect(answeredBy(await read(handler, '/reservations/R101', after: booked)),
        'primary');

    clock.now = clock.now.add(const Duration(milliseconds: 200)); // 5.1 s: oyna tugadi
    expect(answeredBy(await read(handler, '/reservations/R101', after: booked)),
        'replica');
  });

  // ---------------------------------------------------------------- P12b, P12c: karta kompaniyasi
  test('a booking takes the deposit', () async {
    final card = InMemoryCardCompany();
    final handler = newHandler(card: card);

    final booked = await post(handler, maya); // R7, 12-14 noyabr: ikki tun

    expect(booked.statusCode, 201);
    expect(card.charges, {'c-R101': ('charge', 240)});
    expect(card.balances['maya@example.com'], 260, reason: '500 - 240');
  });

  test('a declined deposit books nothing and frees the room', () async {
    final card = InMemoryCardCompany();
    final handler = newHandler(card: card);

    // Alida 100 evro bor; ikki tun 240 turadi.
    final refused = await post(handler,
        {...maya, 'guestName': 'Ali', 'guestEmail': 'ali@example.com'});

    expect(refused.statusCode, 402);
    expect(jsonDecode(await refused.readAsString())['title'], 'DepositDeclined');
    expect(await (await get(handler, search)).readAsString(), bothFree,
        reason: 'xona qo\'yib yuborilgan');
    expect(card.balances['ali@example.com'], 100, reason: 'va pul olinmagan');
  });

  // ---------------------------------------------------------------- P12c Step 4
  test('a repeat while the booking is unfinished is told to wait', () async {
    final app = newApp(afterCharge: (request) => throw CrashForTest(request));
    await expectLater(
        postWithKey(app.handler, 'k-7f3a', maya), throwsA(isA<CrashForTest>()));

    final repeat = await postWithKey(app.handler, 'k-7f3a', maya);

    expect(repeat.statusCode, 409);
    expect(jsonDecode(await repeat.readAsString())['title'], 'BookingInProgress');
    expect(repeat.headers['retry-after'], '1');
  });

  test('a room that goes out of service answers 409 RoomWithdrawn and is refunded', () async {
    late TestApp app;
    app = newApp(afterCharge: (_) => app.desk.outOfService.add('R7'));

    final response = await post(app.handler, maya);

    expect(response.statusCode, 409);
    expect(jsonDecode(await response.readAsString())['title'], 'RoomWithdrawn');
    expect(app.card.balances['maya@example.com'], 500, reason: 'olindi va qaytarildi');
  });

  // ---------------------------------------------------------------- P12c Step 5
  Future<Response> edit(Handler handler, String? text, Map<String, int> basedOn) =>
      put(handler, '/reservations/R101/special-request',
          {'specialRequest': text, 'basedOn': basedOn});

  test('an edit based on the stored version is accepted and counted', () async {
    final handler = newHandler();
    await post(handler, maya);

    final accepted = await edit(handler, 'late checkout', {});

    expect(accepted.statusCode, 200);
    expect(jsonDecode(await accepted.readAsString()), {
      'id': 'R101',
      'specialRequest': 'late checkout',
      'version': {'A': 1},
    });
  });

  test('an edit based on an older version is refused', () async {
    final handler = newHandler();
    await post(handler, maya);
    await edit(handler, 'late checkout', {});

    final stale = await edit(handler, 'early check-in', {}); // saqlanishidan oldin o'qilgan

    expect(stale.statusCode, 409);
    expect(jsonDecode(await stale.readAsString())['title'], 'VersionStale');
  });

  test('two edits that never saw each other are both kept', () async {
    final app = newApp();
    await post(app.handler, maya);
    await edit(app.handler, 'late checkout', {}); // mashina A: endi {"A": 1}

    final clash = await edit(app.handler, 'extra bed', {'B': 1}); // planshet, B mashina, oflayn

    expect(clash.statusCode, 409);
    expect(jsonDecode(await clash.readAsString())['title'], 'EditClash');
    expect(app.store.clashes.length, 1);
    expect(app.store.clashes.first.$1, 'R101');
    expect(app.store.clashes.first.$2, 'late checkout');
    expect(app.store.clashes.first.$4, 'extra bed');
    final read = jsonDecode(await (await get(app.handler, '/reservations/R101')).readAsString());
    expect(read['specialRequest'], 'late checkout');
  });

  test('the same clashing edit sent twice is still one clash', () async {
    final app = newApp();
    await post(app.handler, maya);
    await edit(app.handler, 'late checkout', {});

    await edit(app.handler, 'extra bed', {'B': 1});
    await edit(app.handler, 'extra bed', {'B': 1});

    expect(app.store.clashes.length, 1);
  });

  test('an edit that claims changes machine A never made is a 400', () async {
    final handler = newHandler();
    await post(handler, maya);

    final response = await edit(handler, 'late checkout', {'A': 5});

    expect(response.statusCode, 400);
  });

  // ---------------------------------------------------------------- sotuv katalogi va mehmon ma'lumotlari
  test('the catalog lists hotels with their rooms and the lowest price', () async {
    final handler = newHandler();

    final body = jsonDecode(await (await get(handler, '/hotels')).readAsString());

    expect(body['hotels'][0]['name'], 'Mikas Hotel Test');
    expect(body['hotels'][0]['priceFrom'], 150);
    expect((body['hotels'][0]['rooms'] as List).length, 2);
    expect((await get(handler, '/hotels/nope')).statusCode, 404);
  });

  test('a new guest gets a card on the first deposit, and the booking keeps the party and phone', () async {
    final card = InMemoryCardCompany();
    final handler = newHandler(card: card);

    final booked = await post(handler, <String, Object>{
      ...maya,
      'room': 'R8',
      'guestName': 'Dilnoza',
      'guestEmail': 'Dilnoza@Example.com',
      'guestPhone': '+998 90 123 45 67',
      'adults': 2,
      'children': 1,
    });

    expect(booked.statusCode, 201);
    expect(card.balances['dilnoza@example.com'], newCardLimit - 240);
    final read = jsonDecode(await (await get(handler, '/reservations/R101')).readAsString());
    expect(read['guestPhone'], '+998 90 123 45 67');
    expect(read['adults'], 2);
    expect(read['children'], 1);
  });

  test('a party larger than the room is refused before anything is written', () async {
    final handler = newHandler();

    final refused = await post(handler, <String, Object>{...maya, 'adults': 2, 'children': 1}); // R7 sleeps 2

    expect(refused.statusCode, 400);
    expect(jsonDecode(await refused.readAsString())['title'], 'TooManyGuests');
  });

  test("a guest's bookings are listed by email, newest first", () async {
    final handler = newHandler();
    await post(handler, maya);
    await post(handler, {...maya, 'room': 'R8'});

    final list = jsonDecode(
        await (await get(handler, '/reservations?email=MAYA@example.com')).readAsString());

    expect([for (final r in list['reservations']) r['id']], ['R102', 'R101']);
    expect((await get(handler, '/reservations?email=')).statusCode, 400);
  });

  test('the catalog shows how many bookings each hotel had in the last 24 hours', () async {
    final handler = newHandler();
    await post(handler, maya);

    final hotel = jsonDecode(await (await get(handler, '/hotels/h1')).readAsString());

    expect(hotel['bookings24h'], 1);
    expect(hotel['lastBookedAt'], isNotNull);
    expect(hotel['occupiedTonight'], 0, reason: 'the stay in November is over');
  });

  test('restaurants can be filtered by region', () async {
    final handler = newHandler();

    final all = jsonDecode(await (await get(handler, '/restaurants')).readAsString());
    final none = jsonDecode(await (await get(handler, '/restaurants?region=samarkand')).readAsString());

    expect((all['restaurants'] as List).single['name'], 'Mikas Plov House');
    expect(none['restaurants'], isEmpty);
  });
}
