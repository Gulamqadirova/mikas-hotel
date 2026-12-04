import 'package:hotel_booking/payments/payments.dart';
import 'package:postgres/postgres.dart';

class _RefundRefused implements Exception {}

/// Karta kompaniyasining bazasi (db/payments.sql): har bir chaqiruv o'z tranzaksiyasida va darhol commit.
///
/// Javob bermagan baza (to'xtagan, ulanish muddati 2 s) `unavailable` beradi, so'rov osilib qolmaydi.
class PostgresCardCompany implements CardCompany {
  final Pool _pool;

  PostgresCardCompany(Endpoint endpoint)
      : _pool = Pool.withEndpoints([endpoint],
            settings: PoolSettings(
                maxConnectionCount: 2,
                sslMode: SslMode.disable,
                connectTimeout: const Duration(seconds: 2)));

  /// 08 va 57 sinflari: server o'zi "mavjud emas/to'xtatilgan" deydi. Qolgani (masalan deadlock) haqiqiy nosozlik.
  static bool _unreachable(Object error) {
    if (error is ServerException) {
      final state = error.code;
      return state != null && (state.startsWith('08') || state.startsWith('57'));
    }
    return true; // ulanib bo'lmadi, muddat tugadi yoki ulanish uzildi
  }

  @override
  Future<ChargeStatus> charge(String requestId, String reservationId,
      String guestEmail, num amount) async {
    try {
      return await _pool.runTx((tx) async {
        // 1. So'rov id sini egallaymiz. Ko'rilgan bo'lsa, o'sha vaqtdagi javob qaytadi.
        final claimed = await tx.execute(
            Sql.named('INSERT INTO charges (request_id, reservation_id, guest_email, kind, amount) '
                "VALUES (@id, @reservation, @guest, 'charge', CAST(@amount AS numeric)) "
                'ON CONFLICT (request_id) DO NOTHING'),
            parameters: {
              'id': requestId,
              'reservation': reservationId,
              'guest': guestEmail,
              'amount': amount,
            });
        if (claimed.affectedRows == 0) {
          final seen = await tx.execute(
              Sql.named('SELECT kind FROM charges WHERE request_id = @id'),
              parameters: {'id': requestId});
          return seen.first[0] == 'charge'
              ? ChargeStatus.charged
              : ChargeStatus.declined; // declined yoki void: olish endi hech qachon bo'lmaydi
        }
        // Yangi mehmon: karta birinchi to'lovda ochiladi (newCardLimit). Bor hisobga tegmaydi.
        await tx.execute(
            Sql.named('INSERT INTO accounts (guest_email, balance) '
                'VALUES (@guest, CAST(@limit AS numeric)) ON CONFLICT (guest_email) DO NOTHING'),
            parameters: {'guest': guestEmail, 'limit': newCardLimit});
        // 2. Faqat yopilmagan va puli yetarli hisob mos keladi.
        final taken = await tx.execute(
            Sql.named('UPDATE accounts SET balance = balance - CAST(@amount AS numeric) '
                'WHERE guest_email = @guest AND NOT closed '
                'AND balance >= CAST(@amount AS numeric)'),
            parameters: {'amount': amount, 'guest': guestEmail});
        if (taken.affectedRows == 0) {
          await tx.execute(
              Sql.named("UPDATE charges SET kind = 'declined', amount = 0 WHERE request_id = @id"),
              parameters: {'id': requestId});
          return ChargeStatus.declined;
        }
        return ChargeStatus.charged;
      });
    } catch (error) {
      if (_unreachable(error)) return ChargeStatus.unavailable;
      rethrow;
    }
  }

  @override
  Future<RefundStatus> refund(String requestId, String chargeRequest,
      String reservationId, String guestEmail, num amount) async {
    try {
      return await _pool.runTx((tx) async {
        // 1. Olish id sini avval "void" qilamiz. Qator qaytsa, olish hech qachon bo'lmagan va endi bo'lmaydi:
        // yo'ldagi olish shu qatorga uchrab Declined javob beradi.
        final voided = await tx.execute(
            Sql.named('INSERT INTO charges (request_id, reservation_id, guest_email, kind, amount) '
                "VALUES (@id, @reservation, @guest, 'void', 0) "
                'ON CONFLICT (request_id) DO NOTHING'),
            parameters: {
              'id': chargeRequest,
              'reservation': reservationId,
              'guest': guestEmail,
            });
        if (voided.affectedRows == 1) return RefundStatus.refunded;
        final kind = (await tx.execute(
                Sql.named('SELECT kind FROM charges WHERE request_id = @id'),
                parameters: {'id': chargeRequest}))
            .first[0];
        if (kind != 'charge') return RefundStatus.refunded; // declined yoki void: hech narsa olinmagan
        // 2. Qaytarimning o'z id si: ko'rilgan bo'lsa, pul allaqachon qaytgan.
        final claimed = await tx.execute(
            Sql.named('INSERT INTO charges (request_id, reservation_id, guest_email, kind, amount) '
                "VALUES (@id, @reservation, @guest, 'refund', CAST(@amount AS numeric)) "
                'ON CONFLICT (request_id) DO NOTHING'),
            parameters: {
              'id': requestId,
              'reservation': reservationId,
              'guest': guestEmail,
              'amount': amount,
            });
        if (claimed.affectedRows == 0) return RefundStatus.refunded;
        // 3. Pulni qaytaramiz: yopilgan karta qabul qilmaydi. Istisno butun tranzaksiyani bekor qiladi.
        final given = await tx.execute(
            Sql.named('UPDATE accounts SET balance = balance + CAST(@amount AS numeric) '
                'WHERE guest_email = @guest AND NOT closed'),
            parameters: {'amount': amount, 'guest': guestEmail});
        if (given.affectedRows == 0) throw _RefundRefused();
        return RefundStatus.refunded;
      });
    } on _RefundRefused {
      return RefundStatus.refused;
    } catch (error) {
      if (_unreachable(error)) return RefundStatus.unavailable;
      rethrow;
    }
  }

  Future<void> close() => _pool.close();
}
