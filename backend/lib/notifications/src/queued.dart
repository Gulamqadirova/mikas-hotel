/// P10 natijasi. P12c dan beri bin/main.dart uni ulamaydi (xat outbox orqali, ADR-008), lekin u o'z testlari bilan
/// ishlaydigan holatda qoldi: P10 topshirig'i va ADR-004 ning dalili.
import 'dart:async';
import 'dart:collection';

import 'package:hotel_booking/notifications/notifications.dart';

/// Tasdiqlarni so'rovdan olib, fon ishchisiga beradi.
///
/// NotificationSender va'dasini saqlaydi, shuning uchun BookingService farqni sezmaydi: bron
/// Confirmation topshiradi va davom etadi. O'zgargani: email qachon yuboriladi va ishchi
/// ulgurmaydigan darajada ko'p bo'lsa nima bo'ladi.
///
/// Navbat CHEGARALANGAN. To'lgan bo'lsa tasdiq kutilmaydi, rad etiladi va sanaladi, chunki bronni
/// kutdirmaslik shu sinfning butun maqsadi. Rad etilgan tasdiq muvaffaqiyatsiz bron emas (xona
/// allaqachon mehmonniki), lekin bepul ham emas: `rejected` hisoblagichi narxni ko'rinadigan qiladi.
///
/// Dart bitta isolate'da ishlaydi va `offer` ichida `await` yo'q, shuning uchun hisoblagichlarga
/// qulf kerak emas (kursning C#/Java/Python/Go variantidagi lock o'rnida).
class QueuedNotificationSender implements NotificationSender {
  final NotificationSender _sender;
  final int capacity;
  final Queue<Confirmation> _queue = Queue();
  final List<Future<void>> _workers = [];

  int _accepted = 0;
  int _rejected = 0;
  int _completed = 0;
  int _inFlight = 0;
  bool _stopping = false;
  Completer<void>? _wake; // ishchi navbat bo'sh bo'lganda shuni kutadi

  QueuedNotificationSender(this._sender, {this.capacity = 10, int workers = 1}) {
    for (var number = 0; number < workers; number++) {
      _workers.add(_drain());
    }
  }

  /// Bir urinish: sig'sa navbatga, sig'masa rad etib sanaydi. Hech qachon kutmaydi va tashlamaydi.
  @override
  void sendConfirmation(Confirmation confirmation) {
    if (_queue.length >= capacity) {
      _rejected++;
      return;
    }
    _queue.add(confirmation);
    _accepted++;
    _wake?.complete();
    _wake = null;
  }

  NotificationCounts counts() =>
      NotificationCounts(_accepted, _rejected, _completed, _queue.length);

  /// Ishchilarni to'xtatadi. drain=true bo'lsa avval navbat bo'shatiladi, shunda odobli to'xtatish
  /// hech kimga email qarz qoldirmaydi; drain=false bo'lsa navbatda qolgani jarayon bilan o'ladi.
  Future<void> close({bool drain = true}) async {
    if (drain) {
      while (_queue.isNotEmpty || _inFlight > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
    _stopping = true;
    _wake?.complete();
    _wake = null;
    await Future.wait(_workers);
  }

  Future<void> _drain() async {
    while (!_stopping) {
      if (_queue.isEmpty) {
        final wake = _wake ??= Completer<void>();
        await wake.future;
        continue;
      }
      final confirmation = _queue.removeFirst();
      _inFlight++;
      try {
        await _sender.sendConfirmation(confirmation);
        _completed++;
      } catch (_) {
        // Yuborilmagan tasdiq yo'qoladi va buni aytish shart: u accepted da qoladi, lekin
        // completed bo'lmaydi, ya'ni accepted != completed + queued: ish yo'qolganining belgisi.
      } finally {
        _inFlight--;
      }
    }
  }
}
