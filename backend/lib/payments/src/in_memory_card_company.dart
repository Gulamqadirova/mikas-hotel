import 'package:hotel_booking/payments/payments.dart';

/// Karta kompaniyasi xaritada: demo va testlar uchun. Postgres varianti bilan bir xil qoidalar.
class InMemoryCardCompany implements CardCompany {
  final Map<String, num> balances;
  final Set<String> closed = {};

  /// request id -> (kind, amount). kind: charge, declined, refund, void.
  final Map<String, (String, num)> charges = {};

  /// "charge c-R101", "refund r-R101": qaysi chaqiruvlar kelgani, takrorlari bilan.
  final List<String> calls = [];

  InMemoryCardCompany([Map<String, num> start = startingBalances])
      : balances = Map.of(start);

  @override
  ChargeStatus charge(
      String requestId, String reservationId, String guestEmail, num amount) {
    calls.add('charge $requestId');
    final seen = charges[requestId];
    if (seen != null) {
      return seen.$1 == 'charge' ? ChargeStatus.charged : ChargeStatus.declined;
    }
    final balance = balances.putIfAbsent(guestEmail, () => newCardLimit);
    if (closed.contains(guestEmail) || balance < amount) {
      charges[requestId] = ('declined', 0);
      return ChargeStatus.declined;
    }
    balances[guestEmail] = balance - amount;
    charges[requestId] = ('charge', amount);
    return ChargeStatus.charged;
  }

  @override
  RefundStatus refund(String requestId, String chargeRequest,
      String reservationId, String guestEmail, num amount) {
    calls.add('refund $requestId');
    final original = charges[chargeRequest];
    if (original == null) {
      charges[chargeRequest] = ('void', 0); // olish hech qachon kelmagan va endi kelmaydi
      return RefundStatus.refunded;
    }
    if (original.$1 != 'charge') return RefundStatus.refunded;
    if (charges.containsKey(requestId)) return RefundStatus.refunded;
    if (closed.contains(guestEmail)) return RefundStatus.refused;
    charges[requestId] = ('refund', amount);
    balances[guestEmail] = (balances[guestEmail] ?? 0) + amount;
    return RefundStatus.refunded;
  }
}
