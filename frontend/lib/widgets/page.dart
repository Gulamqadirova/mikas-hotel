import 'package:flutter/material.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/settings.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/home_screen.dart';
import 'package:hotel_app/screens/info_screen.dart';
import 'package:hotel_app/screens/map_screen.dart';
import 'package:hotel_app/screens/my_bookings_screen.dart';
import 'package:hotel_app/screens/restaurants_screen.dart';
import 'package:hotel_app/screens/results_screen.dart';
import 'package:hotel_app/widgets/common.dart';

/// Har sahifaning ramkasi: yuqori navigatsiya, aylanuvchi kontent va pastki qism.
class PageFrame extends StatelessWidget {
  final List<Widget> children;

  const PageFrame({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: context.colors.page),
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: TopBar()),
              SliverList(delegate: SliverChildListDelegate(children)),
              const SliverToBoxAdapter(child: Footer()),
            ],
          ),
        ),
      );
}

Future<void> open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

class Logo extends StatelessWidget {
  final Color? color;

  const Logo({super.key, this.color});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(gradient: Brand.accent, borderRadius: BorderRadius.circular(10)),
            child: const Center(
              child: Text('M', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
            ),
          ),
          const SizedBox(width: 10),
          Text(Brand.name,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: color ?? context.colors.text)),
        ],
      );
}

class TopBar extends StatelessWidget {
  const TopBar({super.key});

  void _home(BuildContext context) => Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()), (_) => false);

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final canPop = Navigator.of(context).canPop();
    final settings = context.settings;
    final links = [
      (Icons.map_outlined, 'nav.map', () => open(context, const MapScreen())),
      (Icons.restaurant_rounded, 'nav.restaurants', () => open(context, const RestaurantsScreen())),
      (Icons.receipt_long_rounded, 'nav.bookings', () => open(context, const MyBookingsScreen())),
    ];
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface.withValues(alpha: 0.92),
        border: Border(bottom: BorderSide(color: context.colors.line)),
      ),
      child: ContentWidth(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            if (canPop)
              IconButton(
                tooltip: context.t('nav.back'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            InkWell(onTap: () => _home(context), child: const Logo()),
            const Spacer(),
            if (wide)
              for (final (icon, key, action) in links)
                TextButton.icon(
                  onPressed: action,
                  icon: Icon(icon, size: 18, color: context.colors.text),
                  label: Text(context.t(key), style: TextStyle(color: context.colors.text)),
                ),
            PopupMenuButton<AppLang>(
              tooltip: context.t('nav.language'),
              initialValue: settings.lang,
              onSelected: (lang) => settings.lang = lang,
              itemBuilder: (_) => [
                for (final lang in AppLang.values)
                  PopupMenuItem(value: lang, child: Text('${lang.short}  ${lang.nativeName}')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.language_rounded, size: 20, color: context.colors.text),
                  const SizedBox(width: 4),
                  Text('${settings.lang.short} · ${context.currency.code}',
                      style: TextStyle(fontWeight: FontWeight.w600, color: context.colors.text)),
                ]),
              ),
            ),
            PopupMenuButton<ThemeMode>(
              tooltip: context.t('nav.theme'),
              initialValue: settings.themeMode,
              onSelected: (mode) => settings.themeMode = mode,
              itemBuilder: (_) => [
                PopupMenuItem(value: ThemeMode.system, child: Text(context.t('theme.system'))),
                PopupMenuItem(value: ThemeMode.light, child: Text(context.t('theme.light'))),
                PopupMenuItem(value: ThemeMode.dark, child: Text(context.t('theme.dark'))),
              ],
              icon: Icon(
                switch (settings.themeMode) {
                  ThemeMode.light => Icons.light_mode_rounded,
                  ThemeMode.dark => Icons.dark_mode_rounded,
                  ThemeMode.system => Icons.brightness_auto_rounded,
                },
                color: context.colors.text,
              ),
            ),
            if (!wide)
              PopupMenuButton<int>(
                icon: Icon(Icons.menu_rounded, color: context.colors.text),
                onSelected: (index) => links[index].$3(),
                itemBuilder: (_) => [
                  for (var i = 0; i < links.length; i++)
                    PopupMenuItem(
                      value: i,
                      child: Row(children: [
                        Icon(links[i].$1, size: 18),
                        const SizedBox(width: 10),
                        Text(context.t(links[i].$2)),
                      ]),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class Footer extends StatelessWidget {
  const Footer({super.key});

  @override
  Widget build(BuildContext context) {
    const regions = ['tashkent', 'samarkand', 'bukhara', 'khorezm', 'fergana', 'andijan', 'tashkent_region'];
    final columns = [
      _FooterColumn(context.t('footer.company'), [
        (context.t('info.about.title'), () => open(context, const InfoScreen(topic: 'about'))),
        (context.t('info.partners.title'), () => open(context, const InfoScreen(topic: 'partners'))),
        (context.t('info.careers.title'), () => open(context, const InfoScreen(topic: 'careers'))),
      ]),
      _FooterColumn(context.t('footer.help'), [
        (context.t('info.support.title'), () => open(context, const InfoScreen(topic: 'support'))),
        (context.t('nav.bookings'), () => open(context, const MyBookingsScreen())),
        (context.t('info.cancellation.title'), () => open(context, const InfoScreen(topic: 'cancellation'))),
        (context.t('info.privacy.title'), () => open(context, const InfoScreen(topic: 'privacy'))),
      ]),
      _FooterColumn(context.t('footer.destinations'), [
        for (final region in regions)
          (
            context.region(region),
            () => open(context, ResultsScreen(query: SearchQuery.initial().copyWith(region: region)))
          ),
      ]),
    ];
    const light = Color(0xDDFFFFFF);
    return Container(
      margin: const EdgeInsets.only(top: 64),
      decoration: BoxDecoration(gradient: context.colors.footer),
      child: ContentWidth(
        padding: const EdgeInsets.fromLTRB(20, 44, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 64,
              runSpacing: 28,
              children: [
                SizedBox(
                  width: 300,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Logo(color: Colors.white),
                      const SizedBox(height: 14),
                      Text(context.t('footer.about'), style: const TextStyle(color: light, height: 1.5)),
                      const SizedBox(height: 16),
                      const _Contact(Icons.phone_rounded, '+998 71 200 77 77'),
                      const _Contact(Icons.mail_rounded, 'support@mikashotel.uz'),
                      const _Contact(Icons.send_rounded, 'Telegram: @mikashotel'),
                      _Contact(Icons.location_on_rounded, context.t('footer.address')),
                    ],
                  ),
                ),
                ...columns,
              ],
            ),
            const Divider(height: 48, color: Color(0x33FFFFFF)),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                Text(context.t('footer.copyright', {'year': DateTime.now().year}),
                    style: const TextStyle(color: light, fontSize: 12)),
                Text(context.t('footer.rates', {'code': context.currency.code}),
                    style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
                Text(context.t('footer.photos'), style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Contact extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Contact(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Icon(icon, size: 16, color: Brand.brightRed),
          const SizedBox(width: 10),
          Flexible(child: Text(text, style: const TextStyle(color: Colors.white))),
        ]),
      );
}

class _FooterColumn extends StatelessWidget {
  final String title;
  final List<(String, VoidCallback)> items;

  const _FooterColumn(this.title, this.items);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 16)),
            const SizedBox(height: 12),
            for (final (label, action) in items)
              InkWell(
                onTap: action,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(label, style: const TextStyle(color: Color(0xCCFFFFFF))),
                ),
              ),
          ],
        ),
      );
}
