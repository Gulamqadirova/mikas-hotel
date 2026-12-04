import 'package:hotel_booking/reservations/reservations.dart';
import 'package:postgres/postgres.dart' hide DateRange; // bizning DateRange (Reservations) bilan to'qnashmasin

/// SQLSTATE 23505: unique_violation. P09 da 23P01 ni ushlagandek, aynan shuni ushlaymiz va boshqasini emas.
const uniqueViolation = '23505';

/// Kalitlarni PostgreSQL da saqlaydi, PostgresReservationStore bilan BIR XIL sessiyada
/// (bir tranzaksiya): kalit va bron birga yoziladi yoki birga yo'qoladi.
class PostgresIdempotencyStore implements IdempotencyStore {
  final Session _session;

  PostgresIdempotencyStore(this._session);

  @override
  Future<KeyClaim> claim(String key, String requestHash) async {
    // SAVEPOINT: PostgreSQL da muvaffaqiyatsiz bayon butun tranzaksiyani zaharlaydi, usiz pastdagi SELECT ishlamasdi.
    await _session.execute('SAVEPOINT claim_key');
    try {
      await _session.execute(
        Sql.named('INSERT INTO idempotency_keys (key, request_hash) VALUES (@key, @hash)'),
        parameters: {'key': key, 'hash': requestHash},
      );
      await _session.execute('RELEASE SAVEPOINT claim_key');
      return const KeyClaim(true);
    } on ServerException catch (error) {
      await _session.execute('ROLLBACK TO SAVEPOINT claim_key');
      if (error.code != uniqueViolation) rethrow; // haqiqiy nosozlik, qayta urinish emas
      // Avval ko'rilgan. Savepointga qaytish rad etilgan qatorni allaqachon unutdi.
      final result = await _session.execute(
        Sql.named('SELECT request_hash, reservation_id FROM idempotency_keys WHERE key = @key'),
        parameters: {'key': key},
      );
      final row = result.first;
      return KeyClaim(false, row[0] as String, row[1] as String?);
    }
  }

  @override
  Future<void> complete(String key, String reservationId) async {
    await _session.execute(
      Sql.named('UPDATE idempotency_keys SET reservation_id = @id WHERE key = @key'),
      parameters: {'id': reservationId, 'key': key},
    );
  }

  @override
  Future<void> release(String key) async {
    await _session.execute(
      Sql.named('DELETE FROM idempotency_keys WHERE key = @key'),
      parameters: {'key': key},
    );
  }

  @override
  Future<void> releaseFor(String reservationId) async {
    await _session.execute(
      Sql.named('DELETE FROM idempotency_keys WHERE reservation_id = @id'),
      parameters: {'id': reservationId},
    );
  }
}
