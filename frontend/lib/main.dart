import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hotel_app/core/api.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/settings.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/screens/home_screen.dart';

void main() => runApp(MikasApp(api: HotelApi(defaultBaseUrl())));

class MikasApp extends StatefulWidget {
  final HotelApi api;

  const MikasApp({super.key, required this.api});

  @override
  State<MikasApp> createState() => _MikasAppState();
}

class _MikasAppState extends State<MikasApp> {
  final _settings = AppSettings();

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onChange);
  }

  void _onChange() => setState(() {});

  @override
  void dispose() {
    _settings.removeListener(_onChange);
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
        api: widget.api,
        settings: _settings,
        child: MaterialApp(
          title: '${Brand.name}: hotel booking',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: _settings.themeMode,
          locale: _settings.lang.locale,
          supportedLocales: AppLang.values.map((lang) => lang.locale),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // Koreys uchun material tarjimasi yo'q bo'lsa, inglizchaga tushadi.
          localeResolutionCallback: (locale, supported) => locale,
          home: const HomeScreen(),
        ),
      );
}
