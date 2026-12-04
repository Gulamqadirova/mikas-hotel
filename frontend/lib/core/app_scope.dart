import 'package:flutter/widgets.dart';
import 'package:hotel_app/core/api.dart';
import 'package:hotel_app/core/settings.dart';

/// Ilova bo'ylab umumiy xizmatlar: API va sozlamalar. Til yoki rejim o'zgarsa, unga bog'liq hamma
/// vidjetlar qayta chiziladi (InheritedNotifier).
class AppScope extends InheritedNotifier<AppSettings> {
  final HotelApi api;

  const AppScope({super.key, required this.api, required AppSettings settings, required super.child})
      : super(notifier: settings);

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope topilmadi');
    return scope!;
  }

  AppSettings get settings => notifier!;
}
