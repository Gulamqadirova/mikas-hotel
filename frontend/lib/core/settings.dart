import 'package:flutter/material.dart';

/// Ilova tillari. Har tilning o'z valyutasi bor: narxlar shunga qarab ko'rsatiladi.
enum AppLang { uz, en, ru, ko }

extension AppLangInfo on AppLang {
  String get nativeName => switch (this) {
        AppLang.uz => "O'zbekcha",
        AppLang.en => 'English',
        AppLang.ru => 'Русский',
        AppLang.ko => '한국어',
      };

  String get short => switch (this) {
        AppLang.uz => 'UZ',
        AppLang.en => 'EN',
        AppLang.ru => 'RU',
        AppLang.ko => 'KO',
      };

  Locale get locale => Locale(name);
}

/// Foydalanuvchi sozlamalari: til, rejim (yorug', qorong'i, tizim) va oxirgi email.
class AppSettings extends ChangeNotifier {
  AppLang _lang;
  ThemeMode _themeMode;

  AppSettings({AppLang lang = AppLang.uz, ThemeMode themeMode = ThemeMode.system})
      : _lang = lang,
        _themeMode = themeMode;

  AppLang get lang => _lang;
  ThemeMode get themeMode => _themeMode;

  /// Oxirgi kiritilgan email (bronlarni qidirishda oldindan to'ldiriladi). Qayta chizishni talab qilmaydi.
  String lastEmail = '';

  set lang(AppLang value) {
    if (value == _lang) return;
    _lang = value;
    notifyListeners();
  }

  set themeMode(ThemeMode value) {
    if (value == _themeMode) return;
    _themeMode = value;
    notifyListeners();
  }

}
