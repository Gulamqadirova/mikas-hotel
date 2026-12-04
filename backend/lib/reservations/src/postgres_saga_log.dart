import 'package:hotel_booking/reservations/reservations.dart';
import 'package:postgres/postgres.dart' hide DateRange; // bizning DateRange (Reservations) bilan to'qnashmasin

/// saga_runs hotel bazasida, qadamning o'z tranzaksiyasi sessiyasida.
class PostgresSagaLog implements SagaLog {
  static const _columns =
      'reservation_id, state, guest_email, CAST(amount AS text), charge_request, refund_request, outcome, note';

  final Session _session;

  PostgresSagaLog(this._session);

  @override
  Future<void> start(SagaRun run) async {
    await _session.execute(
      Sql.named('INSERT INTO saga_runs (reservation_id, state, guest_email, amount, charge_request) '
          'VALUES (@id, @state, @guest, CAST(@amount AS numeric), @charge)'),
      parameters: {
        'id': run.reservationId,
        'state': run.state,
        'guest': run.guestEmail,
        'amount': run.amount,
        'charge': run.chargeRequest,
      },
    );
  }

  @override
  Future<bool> move(SagaRun run, String fromState) async {
    final changed = await _session.execute(
      Sql.named('UPDATE saga_runs SET state = @state, refund_request = @refund, outcome = @outcome, '
          'note = @note, updated_at = now() WHERE reservation_id = @id AND state = @from'),
      parameters: {
        'state': run.state,
        'refund': run.refundRequest,
        'outcome': run.outcome?.label,
        'note': run.note,
        'id': run.reservationId,
        'from': fromState,
      },
    );
    return changed.affectedRows == 1;
  }

  @override
  Future<SagaRun?> find(String reservationId) async {
    final rows = await _session.execute(
      Sql.named('SELECT $_columns FROM saga_runs WHERE reservation_id = @id'),
      parameters: {'id': reservationId},
    );
    return rows.isEmpty ? null : _toRun(rows.first);
  }

  @override
  Future<List<SagaRun>> unfinished() async {
    final rows = await _session.execute(
        "SELECT $_columns FROM saga_runs WHERE state IN ('room_reserved', 'charged', 'compensating') "
        'ORDER BY reservation_id');
    return [for (final row in rows) _toRun(row)];
  }

  SagaRun _toRun(ResultRow row) {
    final outcome = row[6] as String?;
    return SagaRun(row[0] as String, row[1] as String, row[2] as String,
        num.parse(row[3] as String), row[4] as String,
        refundRequest: row[5] as String?,
        outcome: outcome == null ? null : SagaOutcome.fromLabel(outcome),
        note: row[7] as String?);
  }
}
