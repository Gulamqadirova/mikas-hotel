import 'dart:convert';

import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:postgres/postgres.dart' hide DateRange; // bizning DateRange (Reservations) bilan to'qnashmasin

/// db/init.sql dagi exclusion cheklovining nomi. Store faqat shu buzilishni OverlapRejected ga aylantiradi.
const noOverlapConstraint = 'reservations_no_overlap';

Map<String, int> _parseVersion(String text) =>
    (jsonDecode(text) as Map<String, dynamic>)
        .map((name, count) => MapEntry(name, count as int));

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _parseDay(String text) {
  final p = text.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Bronlarni PostgreSQL da saqlaydi. Wiring har bir so'rovga bittadan yaratadi (unit of work):
/// u o'zi bergan bronlarni eslab qoladi, saveChanges esa ularning o'zgarishlarini yozadi.
/// Sanalar matn sifatida uzatiladi va serverda to_date bilan o'giriladi.
class PostgresReservationStore implements ReservationStore {
  final Session _session;
  final Map<String, Room> _rooms;
  final List<Reservation> _loaded = [];

  PostgresReservationStore(this._session, List<Room> rooms)
      : _rooms = {for (final room in rooms) room.number: room};

  @override
  Future<int> count() async {
    final result = await _session.execute('SELECT count(*) FROM reservations');
    return result.first[0] as int;
  }

  @override
  Future<bool> hasOverlap(Room room, DateRange stay) async =>
      await countConfirmed(room, stay) > 0;

  @override
  Future<String> nextReservationId() async {
    // nextval hech qachon bir raqamni ikki chaqiruvchiga bermaydi va tranzaksiya rollback bo'lsa ham qaytmaydi.
    final result = await _session.execute("SELECT nextval('reservation_ids')");
    return 'R${result.first[0]}';
  }

  @override
  Future<void> save(Reservation reservation) async {
    // SAVEPOINT: rad etilgan INSERT faqat o'zini bekor qiladi, so'rovning butun tranzaksiyasi
    // zaharlanmaydi va saveChanges commit qila oladi.
    await _session.execute('SAVEPOINT save_reservation');
    try {
      await _insert(reservation);
      await _session.execute('RELEASE SAVEPOINT save_reservation');
    } on ServerException catch (error) {
      await _session.execute('ROLLBACK TO SAVEPOINT save_reservation');
      if (error.code == '23P01' &&
          (error.constraintName == noOverlapConstraint ||
              error.message.contains(noOverlapConstraint))) {
        throw OverlapRejected(
            '${reservation.room.number} already holds a reservation for these nights.');
      }
      rethrow; // takroriy id yoki boshqa narsa: haqiqiy nosozlik, ikki marta bron emas
    }
  }

  Future<void> _insert(Reservation reservation) async {
    // INSERT darhol bajariladi: cheklov javobini commit da emas, shu yerda beradi.
    await _session.execute(
      Sql.named('INSERT INTO reservations '
          '(id, guest_name, guest_email, guest_phone, adults, children, room, check_in, check_out, status) '
          "VALUES (@id, @guestName, @guestEmail, @guestPhone, @adults, @children, @room, "
          "to_date(@checkIn, 'YYYY-MM-DD'), to_date(@checkOut, 'YYYY-MM-DD'), @status)"),
      parameters: {
        'id': reservation.id,
        'guestName': reservation.guest.name,
        'guestEmail': reservation.guest.email,
        'guestPhone': reservation.guest.phone,
        'adults': reservation.party.adults,
        'children': reservation.party.children,
        'room': reservation.room.number,
        'checkIn': _day(reservation.stay.checkIn),
        'checkOut': _day(reservation.stay.checkOut),
        'status': reservation.status.label,
      },
    );
  }

  static const _columns = 'id, guest_name, guest_email, room, '
      "to_char(check_in, 'YYYY-MM-DD'), to_char(check_out, 'YYYY-MM-DD'), status, "
      'special_request, CAST(version AS text), guest_phone, adults, children, CAST(extract(epoch FROM created_at) * 1000 AS bigint)';

  Reservation _toReservation(ResultRow row) {
    final roomNumber = row[3] as String;
    final reservation = Reservation(
      row[0] as String,
      Guest(row[1] as String, row[2] as String, phone: row[9] as String?),
      _rooms[roomNumber] ?? Room(roomNumber, 'Unknown'),
      DateRange(_parseDay(row[4] as String), _parseDay(row[5] as String)),
      status: ReservationStatus.fromLabel(row[6] as String),
      party: Party(adults: row[10] as int, children: row[11] as int),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row[12] as int),
    )
      ..specialRequest = row[7] as String?
      ..version = _parseVersion(row[8] as String);
    _loaded.add(reservation);
    return reservation;
  }

  @override
  Future<Reservation?> find(String id) async {
    final result = await _session.execute(
      Sql.named('SELECT $_columns FROM reservations WHERE id = @id'),
      parameters: {'id': id},
    );
    return result.isEmpty ? null : _toReservation(result.first);
  }

  @override
  Future<List<Reservation>> findByEmail(String email) async {
    final result = await _session.execute(
      Sql.named('SELECT $_columns FROM reservations WHERE lower(guest_email) = lower(@email) '
          'ORDER BY check_in DESC, id DESC LIMIT 100'),
      parameters: {'email': email},
    );
    return [for (final row in result) _toReservation(row)];
  }

  @override
  Future<int> countConfirmed(Room room, DateRange stay) async {
    // Shu xonaning, shu turish bilan kamida bir tunni baham ko'radigan Pending yoki Confirmed bronlari.
    final result = await _session.execute(
      Sql.named('SELECT count(*) FROM reservations '
          "WHERE room = @room AND status IN ('Pending', 'Confirmed') "
          "AND check_in < to_date(@checkOut, 'YYYY-MM-DD') "
          "AND to_date(@checkIn, 'YYYY-MM-DD') < check_out"),
      parameters: {
        'room': room.number,
        'checkIn': _day(stay.checkIn),
        'checkOut': _day(stay.checkOut),
      },
    );
    return result.first[0] as int;
  }

  /// So'rov oxiri: topilgan har bir bronning holatini qatoriga yozadi.
  Future<void> saveChanges() async {
    for (final reservation in _loaded) {
      await _session.execute(
        Sql.named('UPDATE reservations SET status = @status WHERE id = @id'),
        parameters: {
          'status': reservation.status.label,
          'id': reservation.id,
        },
      );
    }
  }

  @override
  Future<SpecialRequestState?> lockSpecialRequest(String id) async {
    // FOR UPDATE: bir bronning ikki tahriri bir vaqtda kelsa, ketma-ket solishtiriladi, har biri
    // ikkinchisi qoldirgan narsaga qarshi, ikkalasi bir xil eski versiyaga qarshi emas.
    final result = await _session.execute(
      Sql.named('SELECT status, special_request, CAST(version AS text) '
          'FROM reservations WHERE id = @id FOR UPDATE'),
      parameters: {'id': id},
    );
    if (result.isEmpty) return null;
    final row = result.first;
    return SpecialRequestState(
        row[0] as String, row[1] as String?, _parseVersion(row[2] as String));
  }

  @override
  Future<void> writeSpecialRequest(
      String id, String? text, Map<String, int> version) async {
    await _session.execute(
      Sql.named('UPDATE reservations SET special_request = @text, '
          'version = CAST(CAST(@version AS text) AS jsonb) WHERE id = @id'),
      parameters: {'text': text, 'version': jsonEncode(version), 'id': id},
    );
  }

  @override
  Future<void> keepClash(String id, SpecialRequestState kept, String? otherText,
      Map<String, int> otherVersion) async {
    // ON CONFLICT DO NOTHING: planshet bir xil tahrirni ikki marta yuborsa ham bitta to'qnashuv.
    await _session.execute(
      Sql.named('INSERT INTO clashes (reservation_id, kept_request, kept_version, other_request, other_version) '
          'VALUES (@id, @kept, CAST(CAST(@keptVersion AS text) AS jsonb), @other, '
          'CAST(CAST(@otherVersion AS text) AS jsonb)) ON CONFLICT DO NOTHING'),
      parameters: {
        'id': id,
        'kept': kept.text,
        'keptVersion': jsonEncode(kept.version),
        'other': otherText,
        'otherVersion': jsonEncode(otherVersion),
      },
    );
  }
}
