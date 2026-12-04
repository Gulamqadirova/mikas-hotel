import 'package:flutter/widgets.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/currency.dart';
import 'package:hotel_app/core/settings.dart';
import 'package:hotel_app/l10n/strings.dart';

/// Tarjima: `context.t('home.title')`, o'rinbosarlar bilan: `context.t('price.nights', {'n': 3})`.
String translate(AppLang lang, String key, [Map<String, Object?> args = const {}]) {
  final entry = strings[key];
  var text = entry == null ? key : entry[lang.index];
  args.forEach((name, value) => text = text.replaceAll('{$name}', '$value'));
  return text;
}

const _monthsUz = ['yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'];
const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsRu = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
const _weekdays = {
  AppLang.uz: ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'],
  AppLang.en: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  AppLang.ru: ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'],
  AppLang.ko: ['월', '화', '수', '목', '금', '토', '일'],
};

/// "23 dekabr", "Dec 23", "23 декабря", "12월 23일".
String shortDateIn(AppLang lang, DateTime d) => switch (lang) {
      AppLang.uz => '${d.day} ${_monthsUz[d.month - 1]}',
      AppLang.en => '${_monthsEn[d.month - 1]} ${d.day}',
      AppLang.ru => '${d.day} ${_monthsRu[d.month - 1]}',
      AppLang.ko => '${d.month}월 ${d.day}일',
    };

/// "Ju, 4 dekabr 2026", "Fri, Dec 4, 2026", "Пт, 4 декабря 2026", "2026년 12월 4일 (금)".
String longDateIn(AppLang lang, DateTime d) {
  final day = _weekdays[lang]![d.weekday - 1];
  return switch (lang) {
    AppLang.uz || AppLang.ru => '$day, ${shortDateIn(lang, d)} ${d.year}',
    AppLang.en => '$day, ${shortDateIn(lang, d)}, ${d.year}',
    AppLang.ko => '${d.year}년 ${shortDateIn(lang, d)} ($day)',
  };
}

extension L10nContext on BuildContext {
  AppSettings get settings => AppScope.of(this).settings;
  AppLang get lang => settings.lang;
  Currency get currency => Currency.of(lang);

  String t(String key, [Map<String, Object?> args = const {}]) => translate(lang, key, args);

  /// Narx (EUR) tanlangan til valyutasida.
  String money(num eur) => currency.format(eur);

  String shortDate(DateTime d) => shortDateIn(lang, d);
  String longDate(DateTime d) => longDateIn(lang, d);

  String nights(int n) => t('unit.nights', {'n': n});

  String guests(int adults, int children) => children == 0
      ? t('unit.adults', {'n': adults})
      : t('unit.adultsChildren', {'a': adults, 'c': children});

  /// Kalitli lug'atlar: hudud, shahar, turkum, qulaylik, karavot, xona turi, oshxona.
  String region(String key) => t('region.$key');
  String city(String key) => t('city.$key');
  String category(String key) => t('cat.$key');
  String amenity(String key) => t('am.$key');
  String beds(String key) => t('beds.$key');
  String roomType(String key) => t('room.$key');
  String roomAbout(String key) => t('roomAbout.$key');
  String cuisine(String key) => t('cuisine.$key');

  String ratingWord(num rating) => t(rating >= 9
      ? 'rating.superb'
      : rating >= 8.5
          ? 'rating.veryGood'
          : rating >= 8
              ? 'rating.good'
              : 'rating.ok');

  /// "12 daqiqa oldin".
  String ago(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return t('time.justNow');
    if (diff.inMinutes < 60) return t('time.minutes', {'n': diff.inMinutes});
    if (diff.inHours < 24) return t('time.hours', {'n': diff.inHours});
    return t('time.days', {'n': diff.inDays});
  }
}
