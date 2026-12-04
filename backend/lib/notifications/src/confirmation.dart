import 'dart:async';

/// Notifications ning o'z xabari: unga endi Reservation klassi kerak emas.
class Confirmation {
  final String reservationId;
  final String guestEmail;
  final String roomNumber;
  final DateTime checkIn;
  final DateTime checkOut;

  /// P12c: outbox qatori va broker xabari uchun JSON. Sana YYYY-MM-DD ko'rinishida.
  Map<String, String> toJson() => {
        'reservationId': reservationId,
        'guestEmail': guestEmail,
        'roomNumber': roomNumber,
        'checkIn': _day(checkIn),
        'checkOut': _day(checkOut),
      };

  factory Confirmation.fromJson(Map<String, dynamic> json) => Confirmation(
        reservationId: json['reservationId'] as String,
        guestEmail: json['guestEmail'] as String,
        roomNumber: json['roomNumber'] as String,
        checkIn: _parseDay(json['checkIn'] as String),
        checkOut: _parseDay(json['checkOut'] as String),
      );

  const Confirmation({
    required this.reservationId,
    required this.guestEmail,
    required this.roomNumber,
    required this.checkIn,
    required this.checkOut,
  });
}

/// P10: FutureOr, chunki haqiqiy pochta serveri sekin va asinxron. Dart da `await` bo'lmasa so'rov
/// sekin senderni hech qachon kutmagan bo'lardi va xato try/catch dan chiqib ketardi.
abstract interface class NotificationSender {
  FutureOr<void> sendConfirmation(Confirmation confirmation);
}

/// P10: navbatli sender (QueuedNotificationSender) va'da qilgan to'rt hisoblagich.
class NotificationCounts {
  final int accepted;
  final int rejected;
  final int completed;
  final int queued;

  const NotificationCounts(
      this.accepted, this.rejected, this.completed, this.queued);

  Map<String, int> asMap() => {
        'notificationsAccepted': accepted,
        'notificationsRejected': rejected,
        'notificationsCompleted': completed,
        'notificationsQueued': queued,
      };

  @override
  String toString() =>
      'accepted=$accepted rejected=$rejected completed=$completed queued=$queued';
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _parseDay(String text) {
  final p = text.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}
