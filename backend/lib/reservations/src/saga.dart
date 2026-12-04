import 'dart:async';

import 'package:hotel_booking/payments/payments.dart';
import 'package:hotel_booking/reservations/src/booking.dart';
import 'package:hotel_booking/reservations/src/domain.dart';
import 'package:hotel_booking/reservations/src/idempotency.dart';
import 'package:hotel_booking/rooms/rooms.dart';

/// saga_runs.state qiymatlari. Yaxshi o'tgan bron o'tadigan holatlar, tartib bilan: SagaState.roomReserved, SagaState.charged, SagaState.done.
/// Bron qilinmaganlari: SagaState.compensating, SagaState.compensated, SagaState.stuck: bular faqat pulni tasvirlaydi, xona "bron qilinmadi"
/// deb hal qilingan tranzaksiyaning o'zida qo'yib yuborilgan.
abstract final class SagaState {
  static const roomReserved = 'room_reserved';
  static const charged = 'charged';
  static const done = 'done';
  static const compensating = 'compensating';
  static const compensated = 'compensated';
  static const stuck = 'stuck';
  static const unfinished = [SagaState.roomReserved, SagaState.charged, SagaState.compensating];
}

/// Mehmonga nima deyiladi: qaror bilan birga yoziladi, shuning uchun takror ham xuddi shuni eshitadi.
enum SagaOutcome {
  booked('Booked'),
  depositDeclined('DepositDeclined'),

  /// Olish va uning qaytarimi P12b ning "hech narsa olinmagan" deb va'da qilgan Unavailable/NotBooked
  /// javoblari emas: ularning o'z nomi bor, eskilari esa o'z ma'nosini saqlaydi.
  roomWithdrawn('RoomWithdrawn'),
  depositUnconfirmed('DepositUnconfirmed');

  final String label;
  const SagaOutcome(this.label);

  static SagaOutcome fromLabel(String label) =>
      values.firstWhere((outcome) => outcome.label == label);
}

/// saga_runs ning bitta qatori.
class SagaRun {
  final String reservationId;
  final String state;
  final String guestEmail;
  final num amount;
  final String chargeRequest;
  final String? refundRequest;
  final SagaOutcome? outcome;
  final String? note;

  const SagaRun(this.reservationId, this.state, this.guestEmail, this.amount,
      this.chargeRequest,
      {this.refundRequest, this.outcome, this.note});

  SagaRun copy(
          {String? state,
          String? refundRequest,
          SagaOutcome? outcome,
          String? note}) =>
      SagaRun(reservationId, state ?? this.state, guestEmail, amount,
          chargeRequest,
          refundRequest: refundRequest ?? this.refundRequest,
          outcome: outcome ?? this.outcome,
          note: note ?? this.note);
}

/// So'rovga yoki bir xil kalitli takrorga aytiladigan narsa.
class SagaAnswer {
  final String? reservationId;
  final SagaOutcome? outcome;

  /// Saga boshlanmasdan rad etilgan: Unavailable yoki InvalidDates.
  final String? refused;
  final bool inProgress;
  final bool keyReused;

  const SagaAnswer(
      {this.reservationId,
      this.outcome,
      this.refused,
      this.inProgress = false,
      this.keyReused = false});
}

/// saga_runs ombori. Qadam o'z tranzaksiyasida ishlaydi, shuning uchun u bron va kalit bilan bir sessiyada.
abstract interface class SagaLog {
  FutureOr<void> start(SagaRun run);

  /// Compare-and-set: qatorni faqat u hali [fromState] da bo'lsa o'zgartiradi. false: boshqa haydovchi oldin o'tdi.
  FutureOr<bool> move(SagaRun run, String fromState);
  FutureOr<SagaRun?> find(String reservationId);
  FutureOr<List<SagaRun>> unfinished();
}

class InMemorySagaLog implements SagaLog {
  final Map<String, SagaRun> _runs = {};

  @override
  void start(SagaRun run) => _runs[run.reservationId] = run;

  @override
  bool move(SagaRun run, String fromState) {
    if (_runs[run.reservationId]?.state != fromState) return false;
    _runs[run.reservationId] = run;
    return true;
  }

  @override
  SagaRun? find(String reservationId) => _runs[reservationId];

  @override
  List<SagaRun> unfinished() => _runs.values
      .where((run) => SagaState.unfinished.contains(run.state))
      .toList()
    ..sort((a, b) => a.reservationId.compareTo(b.reservationId));
}

/// Bitta qadamning ishi: bron servisi, kalitlar va saga jurnali, hammasi bitta tranzaksiyada.
class HotelWork {
  final BookingService service;
  final IdempotencyStore keys;
  final SagaLog runs;

  const HotelWork(this.service, this.keys, this.runs);
}

/// Saganing bitta qadami = bitta mehmonxona tranzaksiyasi: work qaytsa commit, istisno bo'lsa hammasi bekor.
typedef Hotel = Future<T> Function<T>(Future<T> Function(HotelWork work) work);

/// Boshqa haydovchi bu run ni oldin siljitdi: bu haydovchi to'xtaydi, javobi saga_runs da.
class LostRace implements Exception {
  final String message;
  const LostRace(this.message);

  @override
  String toString() => 'LostRace: $message';
}

class _Started {
  final SagaRun? run;
  final SagaAnswer? answer;
  const _Started(this.run, this.answer);
}

/// Orkestrator. [afterCharge] Step 4 ning qulash kaliti to'xtatadigan joy; [roomsChanged] xonani ushlagan
/// yoki qo'yib yuborgan har bir commit qilingan qadamdan keyin chaqiriladi (qidiruv cache i).
class BookingSaga {
  final Hotel _hotel;
  final CardCompany _card;
  final void Function(String chargeRequest) _afterCharge;
  final FutureOr<void> Function() _roomsChanged;

  BookingSaga(this._hotel, this._card,
      {void Function(String chargeRequest)? afterCharge,
      FutureOr<void> Function()? roomsChanged})
      : _afterCharge = afterCharge ?? ((_) {}),
        _roomsChanged = roomsChanged ?? (() {});

  Future<SagaAnswer> book(Guest guest, Room room, DateRange stay,
      {String? key, String requestHash = '', Party party = const Party()}) async {
    final started = await _hotel<_Started>(
        (work) => _hold(work, guest, room, stay, key, requestHash, party));
    final answerNow = started.answer;
    if (answerNow != null) return answerNow;
    final run = started.run!;
    await _roomsChanged();
    await _drive(run);
    return _hotel<SagaAnswer>((work) async =>
        answerFor(await work.runs.find(run.reservationId), run.reservationId));
  }

  /// Start paytida, ilova so'rov qabul qilishdan oldin: tugallanmagan har bir run o'z holatidan davom ettiriladi.
  /// Har biri uchun (bron, topilgan holat, tugagan holat) qaytaradi.
  Future<List<(String, String, String)>> resumeUnfinished() async {
    final resumed = <(String, String, String)>[];
    final runs = await _hotel<List<SagaRun>>((work) async => await work.runs.unfinished());
    for (final run in runs) {
      await _drive(run);
      final after = await _hotel<SagaRun?>((work) async => await work.runs.find(run.reservationId));
      resumed.add((run.reservationId, run.state, after!.state));
    }
    return resumed;
  }

  // ---------------------------------------------------------------- 1-qadam, so'rovning tranzaksiyasida

  Future<_Started> _hold(HotelWork work, Guest guest, Room room, DateRange stay,
      String? key, String requestHash, Party party) async {
    if (key != null) {
      final claim = await work.keys.claim(key, requestHash);
      if (!claim.claimed) {
        if (claim.storedHash != requestHash) {
          return const _Started(null, SagaAnswer(keyReused: true));
        }
        final id = claim.storedReservationId;
        return _Started(null,
            answerFor(id == null ? null : await work.runs.find(id), id));
      }
    }
    final held = await work.service.hold(guest, room, stay, party: party);
    final id = held.reservationId;
    if (id == null) {
      if (key != null) await work.keys.release(key); // hech narsa yozilmasdan rad etildi: keyingi urinish sinab ko'rsin
      return _Started(null, SagaAnswer(refused: held.outcome));
    }
    // Bron (Pending), uning run i va kaliti: bitta tranzaksiya, chunki ular bitta bazada.
    final run = SagaRun(id, SagaState.roomReserved, guest.email,
        depositPerNight * stay.nights, 'c-$id');
    await work.runs.start(run);
    if (key != null) await work.keys.complete(key, id);
    return _Started(run, null);
  }

  // ---------------------------------------------------------------- 2 dan 4 gacha

  Future<void> _drive(SagaRun run) async {
    // Har bir qadam run ni hozirgi ko'rinishida uzatadi, shunda keyingi qadam shu qadam hal qilganini yozadi.
    try {
      if (run.state == SagaState.roomReserved) run = await _charge(run);
      if (run.state == SagaState.charged) run = await _confirm(run);
      if (run.state == SagaState.compensating) await _refund(run);
    } on LostRace {
      // Bu run ni boshqa haydovchi oldi; uning qarori javob uchun saga_runs da.
    }
  }

  Future<SagaRun> _charge(SagaRun run) async {
    // So'rov id si 1-qadamda bir marta yasalgan va har urinishda o'zgarishsiz yuboriladi: karta kompaniyasi
    // ko'rgan olishga o'z yozuvidan javob beradi va pulni ikki marta olmaydi.
    final status = await _card.charge(
        run.chargeRequest, run.reservationId, run.guestEmail, run.amount);
    if (status == ChargeStatus.charged) {
      _afterCharge(run.chargeRequest);
      final moved = run.copy(state: SagaState.charged);
      await _hotel<void>((work) => _move(work, moved, SagaState.roomReserved));
      return moved;
    }
    if (status == ChargeStatus.declined) {
      // Hech narsa olinmadi, hech narsa qarz emas: to'g'ri SagaState.compensated ga.
      return _notBooked(
          run.copy(state: SagaState.compensated, outcome: SagaOutcome.depositDeclined),
          SagaState.roomReserved);
    }
    // Unavailable: pul o'tdimi, bilmaymiz. Tuzatish o'tdi deb faraz qiladi: karta kompaniyasi hech qachon
    // qilmagan olishning qaytarimi uni void qiladi.
    return _notBooked(
        run.copy(
            state: SagaState.compensating,
            outcome: SagaOutcome.depositUnconfirmed,
            refundRequest: 'r-${run.reservationId}'),
        SagaState.roomReserved);
  }

  Future<SagaRun> _confirm(SagaRun run) async {
    final decided = await _hotel<SagaRun>((work) async {
      if (await work.service.canConfirm(run.reservationId)) {
        final booked = run.copy(state: SagaState.done, outcome: SagaOutcome.booked);
        await _move(work, booked, SagaState.charged); // qadamning birinchi yozuvi
        await work.service.confirm(run.reservationId); // Confirmed va outbox qatori
        return booked;
      }
      // Qabulxona yo'q deydi: depozit olinayotganda xona ishdan chiqdi.
      final refused = run.copy(
          state: SagaState.compensating,
          outcome: SagaOutcome.roomWithdrawn,
          refundRequest: 'r-${run.reservationId}');
      await _decideNotBooked(work, refused, SagaState.charged);
      return refused;
    });
    await _roomsChanged();
    return decided;
  }

  Future<void> _refund(SagaRun run) async {
    final refundRequest = run.refundRequest ?? 'r-${run.reservationId}';
    final status = await _card.refund(refundRequest, run.chargeRequest,
        run.reservationId, run.guestEmail, run.amount);
    if (status == RefundStatus.refunded) {
      await _hotel<void>(
          (work) => _move(work, run.copy(state: SagaState.compensated), SagaState.compensating));
    } else if (status == RefundStatus.refused) {
      // Qayta urinish yordam bermaydi: karta yopilgan. Yozib qo'yiladi, odam topsin.
      final note = 'refund $refundRequest refused: the card is closed';
      await _hotel<void>(
          (work) => _move(work, run.copy(state: SagaState.stuck, note: note), SagaState.compensating));
    }
    // Unavailable: run SagaState.compensating da qoladi, keyingi start qaytarimni yana sinaydi.
  }

  Future<SagaRun> _notBooked(SagaRun decided, String fromState) async {
    await _hotel<void>((work) => _decideNotBooked(work, decided, fromState));
    await _roomsChanged();
    return decided;
  }
}

/// Compare-and-set, har doim qadamning birinchi yozuvi: boshqa haydovchi oldin o'tgan bo'lsa, butun
/// tranzaksiya bekor bo'ladi va bu haydovchi to'xtaydi.
Future<void> _move(HotelWork work, SagaRun run, String fromState) async {
  if (!await work.runs.move(run, fromState)) {
    throw LostRace('${run.reservationId} is no longer $fromState');
  }
}

/// "Bron qilinmadi" qarori bitta tranzaksiyada: run ning yangi holati, xona qo'yib yuborildi, kalit bo'shadi.
/// Xona qaytarimni kutmaydi: bu karta kompaniyasining ishi va uzoq cho'zilishi mumkin.
Future<void> _decideNotBooked(
    HotelWork work, SagaRun decided, String fromState) async {
  await _move(work, decided, fromState);
  await work.service.release(decided.reservationId);
  await work.keys.releaseFor(decided.reservationId);
}

/// So'rov, yoki bir xil kalitli takror, bitta run haqida nima deb eshitadi.
SagaAnswer answerFor(SagaRun? run, String? reservationId) {
  if (run == null) {
    // Saga bo'lmagan davrdagi kalit (P11 javobi) yoki hali yozilmagan: id bo'lsa Booked.
    return reservationId == null
        ? const SagaAnswer(inProgress: true)
        : SagaAnswer(reservationId: reservationId, outcome: SagaOutcome.booked);
  }
  if (run.outcome == null) {
    return SagaAnswer(reservationId: reservationId, inProgress: true);
  }
  return SagaAnswer(reservationId: reservationId, outcome: run.outcome);
}
