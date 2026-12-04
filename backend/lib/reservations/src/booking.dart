import 'dart:async';

import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/reservations/src/domain.dart';
import 'package:hotel_booking/reservations/src/front_desk.dart';
import 'package:hotel_booking/reservations/src/version.dart';
import 'package:hotel_booking/rooms/rooms.dart';

/// BookingService saqlashdan nimani kutadi. Xotiradagi ro'yxat sinxron, PostgreSQL asinxron javob beradi,
/// shuning uchun metodlar FutureOr qaytaradi va servis har bir chaqiruvni `await` qiladi.
abstract interface class ReservationStore {
  FutureOr<int> count();
  FutureOr<bool> hasOverlap(Room room, DateRange stay);
  FutureOr<String> nextReservationId();
  FutureOr<void> save(Reservation reservation);
  FutureOr<Reservation?> find(String id);

  /// Mehmonning hamma bronlari (email bo'yicha), yangilari birinchi.
  FutureOr<List<Reservation>> findByEmail(String email);
  /// P12c: xonani ushlab turgan (Pending yoki Confirmed) va shu tunlarga tegadigan bronlar soni.
  FutureOr<int> countConfirmed(Room room, DateRange stay);

  /// P12c Step 5: maxsus so'rov va versiyani qulflab o'qiydi (PostgreSQL da FOR UPDATE): bir bronning
  /// ikki tahriri ketma-ket solishtiriladi, hech qachon ikkalasi bir xil eski versiyaga qarshi emas.
  FutureOr<SpecialRequestState?> lockSpecialRequest(String id);
  FutureOr<void> writeSpecialRequest(
      String id, String? text, Map<String, int> version);

  /// To'qnashgan tahrir: saqlangan va kelgan tahrir ikkalasi clashes ga yoziladi. Bir xil tahrirni
  /// ikki marta yuborish baribir bitta to'qnashuv.
  FutureOr<void> keepClash(String id, SpecialRequestState kept,
      String? otherText, Map<String, int> otherVersion);
}

/// save() shuni tashlaydi, agar xona shu tunlarga allaqachon Confirmed bronga ega bo'lsa.
/// PostgreSQL da buni `reservations_no_overlap` cheklovi, ro'yxat store'ida save ning o'zi beradi (P09).
class OverlapRejected implements Exception {
  final String message;
  const OverlapRejected(this.message);

  @override
  String toString() => 'OverlapRejected: $message';
}

class BookingResult {
  final String outcome;
  final String? reservationId;

  const BookingResult(this.outcome, [this.reservationId]);

  @override
  String toString() =>
      reservationId == null ? outcome : '$outcome $reservationId';
}

/// Bron qoidasiga egalik qiladi. Faqat Rooms va Notifications ning ochiq kontraktlarini ishlatadi.
/// P07 da qoida o'zgarmadi: faqat saqlash chaqiruvlari oldiga `await` qo'shildi.
/// Mehmon bir tun uchun shuncha evro depozit beradi. Mehmon bekor qilsa depozit qaytarilmaydi:
/// bu mehmonxona qoidasi (docs/adr-007-two-phase-commit.md, ADR-008 saqlab qoldi).
const depositPerNight = 120;

class BookingService {
  final List<Room> rooms;
  final ReservationStore store;
  final NotificationSender notifications;
  final FrontDesk frontDesk;
  final Duration slowStep;

  BookingService(this.rooms, this.store, this.notifications,
      {FrontDesk? frontDesk, this.slowStep = Duration.zero})
      : frontDesk = frontDesk ?? InMemoryFrontDesk();

  Future<List<Room>> findFreeRooms(DateRange stay) async {
    final free = <Room>[];
    for (final room in rooms) {
      if (!await store.hasOverlap(room, stay)) free.add(room);
    }
    return free;
  }

  /// Saga 1-qadam: bronni Pending yozadi, bu xonani ushlab turadi. Hali hech narsa to'lanmagan.
  Future<BookingResult> hold(Guest guest, Room room, DateRange stay,
      {Party party = const Party()}) async {
    if (!stay.isValid()) return const BookingResult('InvalidDates');
    if (!party.isValid) return const BookingResult('InvalidParty');
    if (!await frontDesk.inService(room) || await store.hasOverlap(room, stay)) {
      return const BookingResult('Unavailable');
    }

    // Odatda 0; poyga demosida bu qadam sekinlashtiriladi.
    await Future<void>.delayed(slowStep);

    // P09: id ni store beradi (PostgreSQL da ketma-ketlikdan), qatorlarni sanash o'zi poyga edi.
    final reservation = Reservation(
        await store.nextReservationId(), guest, room, stay, party: party); // Pending tug'iladi
    try {
      await store.save(reservation);
    } on OverlapRejected {
      // Tekshiruv bilan saqlash orasida boshqa so'rov kesishuvchi bronni saqlab ulgurdi.
      // Tekshiruv bajarilganda rost edi, keyin eskirdi. Mehmon baribir bir xil javob oladi.
      return const BookingResult('Unavailable');
    }
    return BookingResult('Held', reservation.id);
  }

  /// Saga 3-qadam, avval so'raladi: ushlab turilgan xona hali ishlayaptimi? Oxirgi so'z qabulxonada.
  Future<bool> canConfirm(String reservationId) async {
    final reservation = await store.find(reservationId);
    return reservation != null && await frontDesk.inService(reservation.room);
  }

  /// Saga 3-qadam: bron Confirmed bo'ladi va tasdiqi shu tranzaksiyada yoziladi (outbox qatori).
  /// Yozib bo'lmagan xabar qadamni yiqitadi: P12c da try/catch yo'q.
  Future<void> confirm(String reservationId) async {
    final reservation = await store.find(reservationId);
    if (reservation == null || !reservation.confirm()) {
      throw StateError('There is no held reservation $reservationId to confirm.');
    }
    // Notifications o'z xabarini oladi: kerakli besh maydon, Reservation emas.
    await notifications.sendConfirmation(Confirmation(
      reservationId: reservation.id,
      guestEmail: reservation.guest.email,
      roomNumber: reservation.room.number,
      checkIn: reservation.stay.checkIn,
      checkOut: reservation.stay.checkOut,
    ));
  }

  /// Saga "bron qilinmadi" deb hal qildi: ushlab turilgan xona qo'yib yuboriladi. Allaqachon qo'yilgani ham joiz.
  Future<void> release(String reservationId) async {
    final reservation = await store.find(reservationId);
    reservation?.release();
  }

  /// Depozitsiz yo'l (demo, poyga, eski testlar): ushlab turadi va darhol tasdiqlaydi.
  Future<BookingResult> reserve(Guest guest, Room room, DateRange stay) async {
    final held = await hold(guest, room, stay);
    final id = held.reservationId;
    if (id == null) return held;
    await confirm(id);
    return BookingResult('Accepted', id);
  }

  /// P12: bitta bron, mehmonning "bronim" sahifasi uchun. Faqat o'qiydi, hech narsani o'zgartirmaydi.
  Future<Reservation?> findReservation(String reservationId) async =>
      await store.find(reservationId);

  /// Mehmonning bronlari ("Mening bronlarim"). Faqat o'qiydi.
  Future<List<Reservation>> reservationsOf(String email) async =>
      await store.findByEmail(email.trim().toLowerCase());

  Future<bool> cancel(String reservationId) async {
    final reservation = await store.find(reservationId);
    return reservation != null && reservation.cancel();
  }

  /// P12c Step 5: maxsus so'rovni o'zgartirish. Tahrir qaysi versiyaga asoslanganini saqlangani bilan
  /// hisoblagichma-hisoblagich solishtiramiz.
  Future<SpecialRequestEdit> editSpecialRequest(
      String reservationId, String? text, Map<String, int> basedOn) async {
    final current = await store.lockSpecialRequest(reservationId);
    if (current == null || current.status != ReservationStatus.confirmed.label) {
      return const SpecialRequestEdit('NotFound');
    }
    if ((basedOn[machine] ?? 0) > (current.version[machine] ?? 0)) {
      return const SpecialRequestEdit('Ahead'); // o'z o'zgarishlarini faqat shu mashina sanaydi
    }
    final comparison = compare(basedOn, current.version);
    if (comparison == Comparison.same || comparison == Comparison.newer) {
      final version = advance(basedOn, current.version);
      await store.writeSpecialRequest(reservationId, text, version);
      return SpecialRequestEdit('Applied', text, version);
    }
    if (comparison == Comparison.older) {
      if (current.text == text) {
        // Javobi yo'qolgan bir xil tahrir qayta keldi: u allaqachon saqlangan.
        return SpecialRequestEdit('Applied', current.text, current.version);
      }
      return const SpecialRequestEdit('Stale');
    }
    await store.keepClash(reservationId, current, text, basedOn);
    return const SpecialRequestEdit('Clash');
  }
}
