/// Hotel booking (P03-P13): ilovaning yagona kirish nuqtasi va wiring.
///
/// dart run bin/main.dart          API: http://localhost:5080 (avval: docker compose up -d --wait)
/// dart run bin/main.dart --demo   P06 demosi, ma'lumotlar xotirada
/// dart run bin/main.dart --race   ikki mehmon bir vaqtda bitta xonani bron qiladi (P09)
///
/// Muhit o'zgaruvchilari (hammasi ixtiyoriy):
///   HOTEL_PORT (5080), HOTEL_HOST (localhost; telefon uchun 0.0.0.0), HOTEL_CORS=1 (Flutter web uchun)
///   HOTEL_DB_PORT (5432), HOTEL_REPLICA_PORT (5433), HOTEL_PAYMENTS_PORT (5434),
///   HOTEL_REDIS_PORT (6379), HOTEL_BROKER_PORT (6380)
///   HOTEL_READ_YOUR_WRITES_SECONDS (5)   o'z yozuvini primary dan o'qish oynasi (P12)
///   HOTEL_SLOW_STEP (soniya)             tekshirish va saqlash orasini kengaytiradi (P09 poygasi)
///   HOTEL_EMAIL_SECONDS (soniya)         email xizmatining sekinligi (P10, P12c)
///   HOTEL_CRASH_BEFORE_MARK=1            relay publish dan keyin, belgilashdan oldin o'ladi (P12c Step 2)
///   HOTEL_CRASH_AFTER_CHARGE=1           karta pulni olgach, saga yozib qo'ymasdan oldin o'ladi (P12c Step 4)
library;

import 'dart:io';

import 'package:hotel_booking/api/api.dart';
import 'package:hotel_booking/api/availability_cache.dart';
import 'package:hotel_booking/api/reads.dart';
import 'package:hotel_booking/api/stats.dart';
import 'package:postgres/postgres.dart' hide DateRange; // bizning DateRange (Reservations) bilan to'qnashmasin
import 'package:redis/redis.dart';
import 'package:shelf/shelf.dart' show Handler, Middleware, Pipeline, Response, createMiddleware;
import 'package:shelf/shelf_io.dart' as io;

// Wiring: ichki (src/) kodni nomlashi mumkin bo'lgan yagona ilova fayli.
import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/payments/src/postgres_card_company.dart';
import 'package:hotel_booking/notifications/src/senders.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/reservations/src/in_memory_reservation_store.dart';
import 'package:hotel_booking/reservations/src/postgres_booking_activity.dart';
import 'package:hotel_booking/reservations/src/postgres_front_desk.dart';
import 'package:hotel_booking/reservations/src/postgres_idempotency_store.dart';
import 'package:hotel_booking/reservations/src/postgres_reservation_store.dart';
import 'package:hotel_booking/reservations/src/postgres_saga_log.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:hotel_booking/rooms/src/in_memory_room_catalog.dart';
import 'package:hotel_booking/rooms/src/postgres_room_catalog.dart';
import 'package:hotel_booking/rooms/src/postgres_room_directory.dart';

const r7 = Room('R7', 'Standard');
const r8 = Room('R8', 'Deluxe');
const maya = Guest('Maya', 'maya@example.com');
const omar = Guest('Omar', 'omar@example.com');
const nora = Guest('Nora', 'nora@example.com');

final RoomCatalog catalog = InMemoryRoomCatalog([r7, r8]);

DateRange nov(int checkIn, int checkOut) =>
    DateRange(DateTime(2026, 11, checkIn), DateTime(2026, 11, checkOut));

String names(List<Room> rooms) => rooms.map((room) => room.number).join(', ');

// Kursdagi kutilgan chiqish "True"/"False" shaklida.
String flag(bool value) => value ? 'True' : 'False';

Future<void> runDemo() async {
  final store = InMemoryReservationStore();
  final email = EmailNotificationSender();
  final service = BookingService(await catalog.all(), store, email);

  print('Free rooms 12-14 Nov: ${names(await service.findFreeRooms(nov(12, 14)))}');
  print('Maya books R7 12-14 Nov: ${await service.reserve(maya, r7, nov(12, 14))}');
  print('Omar books R7 13-15 Nov: ${await service.reserve(omar, r7, nov(13, 15))}');
  print('Nora books R7 14-16 Nov: ${await service.reserve(nora, r7, nov(14, 16))}');
  print('Omar books R8 15-15 Nov: ${await service.reserve(omar, r8, nov(15, 15))}');
  print('Free rooms 12-14 Nov: ${names(await service.findFreeRooms(nov(12, 14)))}');
  print('Maya cancels R101: ${flag(await service.cancel('R101'))}');
  print('Free rooms 12-14 Nov: ${names(await service.findFreeRooms(nov(12, 14)))}');
  print('Confirmation emails sent: ${email.sent}');
}

Future<void> runRace() async {
  final store = InMemoryReservationStore();
  // Har bir so'rov tekshirish va saqlash orasida yarim soniya sarflaydi.
  final service = BookingService(
      await catalog.all(), store, EmailNotificationSender(),
      slowStep: const Duration(milliseconds: 500));
  final stay = nov(12, 14);

  print('Maya and Omar both book R7 for 12-14 Nov at the same moment...');
  final mayaRequest = service.reserve(maya, r7, stay);
  await Future<void>.delayed(const Duration(milliseconds: 100)); // Omar biroz keyin bosadi
  final omarRequest = service.reserve(omar, r7, stay);

  final mayaResult = await mayaRequest;
  final omarResult = await omarRequest;

  print('Maya: $mayaResult');
  print('Omar: $omarResult');
  final confirmed = await store.countConfirmed(r7, stay);
  print('Confirmed reservations for R7 on 12-14 Nov: $confirmed');
  print(confirmed > 1
      ? 'Double booking! Both requests checked before either one saved.'
      : 'Only one guest has R7.');
}

const _corsHeaders = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
  'access-control-allow-headers': 'content-type, idempotency-key',
  'access-control-expose-headers': 'retry-after, hotel-read-from',
};

Future<void> runApi() async {
  // Web ilova wiring'i: docker-compose.yml dagi PostgreSQL (HOTEL_DB_PORT faqat 5432 band bo'lsa).
  final dbPort = int.parse(Platform.environment['HOTEL_DB_PORT'] ?? '5432');
  final pool = Pool.withEndpoints(
    [
      Endpoint(
        host: 'localhost',
        port: dbPort,
        database: 'hotel',
        username: 'hotel',
        password: 'hotel',
      ),
    ],
    settings: PoolSettings(maxConnectionCount: 4, sslMode: SslMode.disable),
  );
  // P12: xuddi shu jadvallar replica da, ikkinchi pool orqali: bitta pool bitta baza.
  final replicaPool = Pool.withEndpoints(
    [
      Endpoint(
        host: 'localhost',
        port: int.parse(Platform.environment['HOTEL_REPLICA_PORT'] ?? '5433'),
        database: 'hotel',
        username: 'hotel',
        password: 'hotel',
      ),
    ],
    settings: PoolSettings(
        maxConnectionCount: 4,
        sslMode: SslMode.disable,
        connectTimeout: const Duration(seconds: 2)),
  );
  final ownWrites = ReadYourWrites(
      DateTime.now,
      Duration(
          seconds: int.parse(
              Platform.environment['HOTEL_READ_YOUR_WRITES_SECONDS'] ?? '5')));
  final rooms = await PostgresRoomCatalog(pool).all();

  // Katalog kamdan-kam o'zgaradi: bir daqiqa xotirada turadi, keyin bazadan qayta o'qiladi.
  // Bron faolligi esa har so'rovda o'qiladi (bitta guruhlangan so'rov).
  (List<HotelInfo>, List<RestaurantInfo>)? catalogCopy;
  var catalogReadAt = DateTime.fromMillisecondsSinceEpoch(0);
  Future<(List<HotelInfo>, List<RestaurantInfo>)> loadCatalog() async {
    if (catalogCopy == null ||
        DateTime.now().difference(catalogReadAt) > const Duration(minutes: 1)) {
      final directory = PostgresRoomDirectory(pool);
      catalogCopy = (await directory.hotels(), await directory.restaurants());
      catalogReadAt = DateTime.now();
    }
    return catalogCopy!;
  }
  // P12c: xatni bron yubormaydi: u outbox qatorini yozadi, xabarni relay brokerga uzatadi, xatni email xizmati
  // yuboradi. HOTEL_EMAIL_SECONDS faqat shu xizmatning sekinligi: bron endi uni kutmaydi.
  final email = EmailNotificationSender(
      sendDelay: Duration(
          milliseconds:
              (double.parse(Platform.environment['HOTEL_EMAIL_SECONDS'] ?? '0') * 1000).round()));
  final stats = Stats();
  // Step 1: tekshirish bilan saqlash orasini kengaytiradi, shunda poyga har ishga tushirishda yuz beradi.
  final slowStep = Duration(
      milliseconds: (double.parse(Platform.environment['HOTEL_SLOW_STEP'] ?? '0') * 1000).round());

  // Redis docker-compose.yml dan (HOTEL_REDIS_PORT faqat 6379 band bo'lsa).
  final redisPort = int.parse(Platform.environment['HOTEL_REDIS_PORT'] ?? '6379');
  final redis = await RedisConnection().connect('localhost', redisPort);
  await redis.send_object(['PING']); // Redis ishlamayotgan bo'lsa shu yerda to'xtaymiz
  final cache = AvailabilityCache(RedisKeyValueStore(redis));

  // P12c: karta kompaniyasi: boshqa kompaniyaning bazasi, o'zi darhol commit qiladi. To'xtagan baza
  // ikki soniyada javob beradi (unavailable), bron osilib qolmaydi.
  final card = PostgresCardCompany(Endpoint(
    host: 'localhost',
    port: int.parse(Platform.environment['HOTEL_PAYMENTS_PORT'] ?? '5434'),
    database: 'payments',
    username: 'hotel',
    password: 'hotel',
  ));

  // Bitta oddiy so'rov (bekor qilish, maxsus so'rov): hotel bazasida o'z tranzaksiyasi. 2xx bo'lmagan javob
  // (404, 409...) tranzaksiyani bekor qiladi, kalit ham qolmaydi.
  Future<T> unitOfWork<T>(
      Future<T> Function(BookingService service, IdempotencyStore keys) work) {
    return pool.withConnection((hotel) async {
      await hotel.execute('BEGIN');
      final T result;
      try {
        final store = PostgresReservationStore(hotel, rooms);
        result = await work(
            BookingService(rooms, CountingReservationStore(store, stats),
                OutboxNotificationSender(hotel),
                frontDesk: PostgresFrontDesk(hotel), slowStep: slowStep),
            PostgresIdempotencyStore(hotel));
        await store.saveChanges();
      } catch (_) {
        await hotel.execute('ROLLBACK');
        rethrow;
      }
      final failed = result is Response &&
          result.context[commitAnyway] != true &&
          (result.statusCode < 200 || result.statusCode >= 300);
      await hotel.execute(failed ? 'ROLLBACK' : 'COMMIT');
      return result;
    });
  }

  // P12c: saganing bitta qadami = bitta hotel tranzaksiyasi: bronlar, kalitlar va saga_runs bitta sessiyada.
  // work qaytsa commit; istisno hammasini bekor qiladi.
  Future<T> hotelStep<T>(Future<T> Function(HotelWork work) work) {
    return pool.withConnection((session) async {
      await session.execute('BEGIN');
      try {
        final store = PostgresReservationStore(session, rooms);
        final service = BookingService(rooms, CountingReservationStore(store, stats),
            OutboxNotificationSender(session),
            frontDesk: PostgresFrontDesk(session), slowStep: slowStep);
        final done = await work(HotelWork(service, PostgresIdempotencyStore(session), PostgresSagaLog(session)));
        await store.saveChanges();
        await session.execute('COMMIT');
        return done;
      } catch (_) {
        await session.execute('ROLLBACK');
        rethrow;
      }
    });
  }

  // Step 4: karta pulni oldi, saga hali yozib qo'ymadi.
  void afterCharge(String chargeRequest) {
    if (Platform.environment['HOTEL_CRASH_AFTER_CHARGE'] == '1') {
      print('HOTEL_CRASH_AFTER_CHARGE: $chargeRequest is charged and the run still says room_reserved'
          ' - stopping now.');
      exit(1);
    }
  }

  // Qidiruv cache i bronni hal qilmasligi kerak. Yetib bo'lmasa bir marta aytamiz va o'tkazib yuboramiz:
  // tozalanmagan javob 30 soniya ichida o'zi eskiradi.
  Future<void> roomsChanged() async {
    try {
      await cache.invalidate();
    } catch (_) {
      print('Search cache: not cleared - a search can be up to 30 seconds old.');
    }
  }

  final saga = BookingSaga(hotelStep, card, afterCharge: afterCharge, roomsChanged: roomsChanged);

  // Step 4: ilova birorta so'rov qabul qilmasdan oldin, qulash yarim qoldirgan har bir bron saga_runs aytgan
  // joydan davom ettiriladi: so'rov ishlatadigan kodning o'zi, shuning uchun davom ettirilgan olish o'sha olish.
  for (final (reservationId, found, ended) in await saga.resumeUnfinished()) {
    print('Recovery: $reservationId was $found, now $ended.');
  }

  // P12c Step 2: outbox -> broker -> email xizmati. Relay va xizmat har biri o'z ulanishida ishlaydi.
  final servicePool = Pool.withEndpoints([
    Endpoint(host: 'localhost', port: dbPort, database: 'hotel', username: 'hotel', password: 'hotel'),
  ], settings: PoolSettings(maxConnectionCount: 3, sslMode: SslMode.disable));
  final brokerPort = int.parse(Platform.environment['HOTEL_BROKER_PORT'] ?? '6380');
  Future<Command> connectBroker() => RedisConnection().connect('localhost', brokerPort);
  final relayBroker = RedisStreamBroker(connectBroker);
  final emailBroker = RedisStreamBroker(connectBroker);
  await relayBroker.ensureGroup(); // broker ishlamayotgan bo'lsa shu yerda to'xtaymiz
  final relay = OutboxRelay(PostgresOutbox(servicePool), relayBroker, beforeMark: (note) {
    if (Platform.environment['HOTEL_CRASH_BEFORE_MARK'] == '1') {
      print('HOTEL_CRASH_BEFORE_MARK: note ${note.id} is published and not yet marked sent - stopping now.');
      exit(1);
    }
  });
  final emailService = EmailService(emailBroker, PostgresEmailLog(servicePool), email);
  relay.start();
  emailService.start();

  // P12: bitta o'qish, so'ralgan bazada. Tranzaksiya commit qilinmaydi va hech narsa saqlanmaydi:
  // o'qish hech narsani o'zgartirmaydi. Replica javob bermasa (to'xtagan, qayta ishga tushayotgan,
  // ulanishni rad etayotgan) o'qish primary da qayta so'raladi, u doim javobga ega; sarlavha shuni aytadi.
  Future<T> readOn<T>(Pool database, Future<T> Function(BookingService) work) =>
      database.run((session) => work(BookingService(
          rooms,
          CountingReservationStore(PostgresReservationStore(session, rooms), stats),
          email)));

  Future<ReadAnswer<T>> reads<T>(
      ReadFrom wanted, Future<T> Function(BookingService service) work) async {
    if (wanted == ReadFrom.replica) {
      try {
        return ReadAnswer(await readOn(replicaPool, work), ReadFrom.replica);
      } catch (error) {
        // Faqat ulanish/oqim xatolari. So'rovning o'zidagi server xatosi nosozlik, uni yashirmaymiz.
        if (error is ServerException) rethrow;
        print('The replica did not answer ($error); reading from the primary.');
      }
    }
    return ReadAnswer(await readOn(pool, work), ReadFrom.primary);
  }

  // Step 4: ikkinchi nusxa HOTEL_PORT=5081 bilan, xuddi shu bazaga qarshi ishga tushadi.
  final port = int.parse(Platform.environment['HOTEL_PORT'] ?? '5080');
  // Flutter web brauzerda ishlasa, brauzer boshqa port (origin) ga so'rovni faqat CORS sarlavhalari bilan o'tkazadi.
  // Faqat ishlab chiqish uchun: HOTEL_CORS=1. Telefon va desktop ilovalarga kerak emas.
  final Middleware cors = Platform.environment['HOTEL_CORS'] == '1'
      ? createMiddleware(
          requestHandler: (request) => request.method == 'OPTIONS'
              ? Response.ok('', headers: _corsHeaders)
              : null,
          responseHandler: (response) => response.change(headers: _corsHeaders))
      : (Handler inner) => inner;
  final server = await io.serve(
      const Pipeline().addMiddleware(cors).addHandler(createApp(rooms, unitOfWork, stats, cache,
          saga: saga,
          catalog: () async => (await loadCatalog()).$1,
          restaurants: () async => (await loadCatalog()).$2,
          activity: () => PostgresBookingActivity(pool).byRoom(DateTime.now()),
          reads: reads,
          ownWrites: ownWrites)),
      Platform.environment['HOTEL_HOST'] ?? 'localhost', port);
  print('Hotel booking API: http://localhost:${server.port}');

  // Ctrl+C: relay va xizmat to'xtaydi. Navbatda hech narsa yo'q, qarz outbox da turadi va kelasi start davom ettiradi.
  ProcessSignal.sigint.watch().listen((_) async {
    print('Stopping the app...');
    relay.stop();
    emailService.stop();
    await server.close();
    exit(0);
  });
}

Future<void> main(List<String> args) async {
  if (args.contains('--race')) {
    await runRace();
  } else if (args.contains('--demo')) {
    await runDemo();
  } else {
    await runApi();
  }
}
