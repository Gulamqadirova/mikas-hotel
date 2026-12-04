import 'package:hotel_booking/rooms/rooms.dart';

// Turish muddati: check-in kuni kiradi, check-out kuni kirmaydi (half-open).
class DateRange {
  final DateTime checkIn;
  final DateTime checkOut;

  const DateRange(this.checkIn, this.checkOut);

  bool isValid() => checkOut.isAfter(checkIn);

  /// Tunlar soni. UTC dan hisoblanadi, shunda vaqt zonasi o'zgargan kunlar adashtirmaydi.
  int get nights => DateTime.utc(checkOut.year, checkOut.month, checkOut.day)
      .difference(DateTime.utc(checkIn.year, checkIn.month, checkIn.day))
      .inDays;

  // Ikki turish kamida bitta tunni baham ko'rsa, ular kesishadi.
  bool overlaps(DateRange other) =>
      checkIn.isBefore(other.checkOut) && other.checkIn.isBefore(checkOut);
}

class Guest {
  final String name;
  final String email;

  /// Ixtiyoriy: qabulxona bog'lanishi uchun.
  final String? phone;

  const Guest(this.name, this.email, {this.phone});
}

/// Xonada nechta kishi turadi.
class Party {
  final int adults;
  final int children;

  const Party({this.adults = 1, this.children = 0});

  int get size => adults + children;

  /// Kamida bitta katta yosh, hammasi bo'lib 1..12 kishi.
  bool get isValid => adults >= 1 && children >= 0 && size <= 12;
}

/// `label` — bazadagi `status` ustuni qiymati (db/init.sql dagi CHECK bilan bir xil).
enum ReservationStatus {
  /// P12c: saga hali depozit olmoqda. Bron hali yo'q, lekin xona ushlab turilgan:
  /// Confirmed yoki Cancelled bo'lguncha boshqa hech kim shu tunlarni ola olmaydi.
  pending('Pending'),
  confirmed('Confirmed'),
  cancelled('Cancelled');

  final String label;
  const ReservationStatus(this.label);

  static ReservationStatus fromLabel(String label) =>
      values.firstWhere((status) => status.label == label);
}

/// Xonani ushlab turadigan holatlar. Pending semantik qulf: baza uning ma'nosini bilmaydi,
/// shuning uchun "xona bo'shmi?" deb so'raydigan har bir so'rov uni sanashi kerak.
const holdsTheRoom = {ReservationStatus.pending, ReservationStatus.confirmed};

class Reservation {
  final String id;
  final Guest guest;
  final Room room;
  final DateRange stay;
  ReservationStatus status;

  /// P12c Step 5: mehmon so'ragan narsa (null: hech narsa) va har bir mashina uchun bittadan hisoblagich.
  String? specialRequest;
  Map<String, int> version = {};

  /// Xonada turadiganlar soni.
  final Party party;

  /// Bron qachon yaratilgan (katalogdagi "so'nggi bronlar" uchun).
  final DateTime createdAt;

  Reservation(this.id, this.guest, this.room, this.stay,
      {this.status = ReservationStatus.pending, this.party = const Party(), DateTime? createdAt})
      : createdAt = createdAt ?? DateTime.now();

  // Xonani ushlab turgan bron, xona bir xil bo'lsa va kamida bir tun kesishsa, to'sib turadi.
  bool blocks(Room otherRoom, DateRange otherStay) =>
      holdsTheRoom.contains(status) &&
      room == otherRoom &&
      stay.overlaps(otherStay);

  /// P12c: saganing oxirgi qadami. Faqat ushlab turilgan bronni tasdiqlash mumkin.
  bool confirm() {
    if (status != ReservationStatus.pending) return false;
    status = ReservationStatus.confirmed;
    return true;
  }

  /// P12c: saga "bron qilinmadi" deb hal qildi, ushlab turilgan xona qo'yib yuboriladi.
  bool release() {
    if (status != ReservationStatus.pending) return false;
    status = ReservationStatus.cancelled;
    return true;
  }

  /// Mehmonning o'z bekor qilishi: faqat Confirmed bron.
  bool cancel() {
    if (status != ReservationStatus.confirmed) return false;
    status = ReservationStatus.cancelled;
    return true;
  }
}
