import 'dart:async';

import 'package:hotel_booking/notifications/notifications.dart';

/// Simulyatsiya: yuboradigan emaillarni sanaydi, tarmoq kerak emas.
/// [sendDelay] uni haqiqiy pochta serveridek sekin qiladi (P10 Step 1: HOTEL_EMAIL_SECONDS=1);
/// 4 ms lik bron shunday qilib bir soniyalik so'rovga aylanadi.
class EmailNotificationSender implements NotificationSender {
  final Duration sendDelay;
  int sent = 0;

  EmailNotificationSender({this.sendDelay = Duration.zero});

  @override
  Future<void> sendConfirmation(Confirmation confirmation) async {
    if (sendDelay > Duration.zero) await Future<void>.delayed(sendDelay);
    sent++;
  }
}

/// Simulyatsiya, email sender kabi.
class SmsNotificationSender implements NotificationSender {
  int sent = 0;

  @override
  void sendConfirmation(Confirmation confirmation) {
    sent++;
  }
}
