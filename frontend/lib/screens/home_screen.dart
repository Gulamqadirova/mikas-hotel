import 'package:flutter/material.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/hotel_screen.dart';
import 'package:hotel_app/screens/map_screen.dart';
import 'package:hotel_app/screens/restaurants_screen.dart';
import 'package:hotel_app/screens/results_screen.dart';
import 'package:hotel_app/widgets/cards.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';
import 'package:hotel_app/widgets/search_panel.dart';

/// Bosh sahifa: qidiruv, afzalliklar, turkumlar, yo'nalishlar, mehmonxonalar, restoranlar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<Catalog>? _catalog;
  var _query = SearchQuery.initial();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _catalog ??= AppScope.of(context).api.catalog();
  }

  void _reload() => setState(() => _catalog = AppScope.of(context).api.catalog());

  void _search(SearchQuery query) {
    setState(() => _query = query);
    open(context, ResultsScreen(query: query));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Catalog>(
        future: _catalog,
        builder: (context, snapshot) {
          final catalog = snapshot.data;
          return PageFrame(children: [
            _Hero(
              cover: catalog != null && catalog.hotels.isNotEmpty ? catalog.hotels.first.cover : '',
              search: SearchPanel(initial: _query, regions: catalog?.regions ?? const [], onSearch: _search),
            ),
            const SizedBox(height: 36),
            const ContentWidth(child: _Benefits()),
            if (snapshot.hasError)
              ContentWidth(child: MessageBlock.error(context, snapshot.error, onRetry: _reload))
            else if (catalog == null)
              const LoadingBlock()
            else ...[
              const SizedBox(height: 48),
              ContentWidth(
                child: _Categories(
                  catalog: catalog,
                  onTap: (category) => _search(_query.copyWith(category: category)),
                ),
              ),
              const SizedBox(height: 48),
              ContentWidth(
                child: _Destinations(
                  catalog: catalog,
                  onTap: (region) => _search(_query.copyWith(region: region)),
                ),
              ),
              const SizedBox(height: 48),
              ContentWidth(
                child: _Hotels(
                  hotels: catalog.hotels.take(8).toList(),
                  onTap: (hotel) => open(context, HotelScreen(hotel: hotel, query: _query)),
                  onSeeAll: () => _search(_query),
                ),
              ),
              const SizedBox(height: 48),
              ContentWidth(
                child: _Restaurants(
                  restaurants: catalog.restaurants.take(4).toList(),
                  catalog: catalog,
                  onSeeAll: () => open(context, const RestaurantsScreen()),
                ),
              ),
              const SizedBox(height: 48),
              ContentWidth(child: _Promise(onMap: () => open(context, const MapScreen()))),
            ],
          ]);
        },
      );
}

class _Hero extends StatelessWidget {
  final String cover;
  final Widget search;

  const _Hero({required this.cover, required this.search});

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return Stack(
      children: [
        Positioned.fill(child: NetImage(cover)),
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: Brand.heroOverlay))),
        ContentWidth(
          padding: EdgeInsets.fromLTRB(20, wide ? 84 : 44, 20, wide ? 84 : 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Pill(context.t('home.badge'), color: Brand.gold, icon: Icons.verified_rounded),
              const SizedBox(height: 18),
              Text(
                context.t('home.title'),
                style: (wide ? Theme.of(context).textTheme.displayMedium : Theme.of(context).textTheme.headlineMedium)
                    ?.copyWith(fontWeight: FontWeight.w800, height: 1.1, color: Colors.white),
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Text(context.t('home.subtitle'),
                    style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 17, height: 1.5)),
              ),
              const SizedBox(height: 30),
              search,
            ],
          ),
        ),
      ],
    );
  }
}

class _Benefits extends StatelessWidget {
  const _Benefits();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.bolt_rounded, 'ben.instant'),
      (Icons.credit_card_rounded, 'ben.deposit'),
      (Icons.verified_user_rounded, 'ben.secure'),
      (Icons.support_agent_rounded, 'ben.support'),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final cols = columnsFor(constraints.maxWidth);
      final width = (constraints.maxWidth - 16 * (cols - 1)) / cols;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          for (final (icon, key) in items)
            SizedBox(
              width: width,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            color: Brand.red.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                        child: Icon(icon, color: context.colors.accentText),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t('$key.t'), style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(context.t('$key.b'), style: TextStyle(color: context.colors.muted, height: 1.4)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

class _Categories extends StatelessWidget {
  final Catalog catalog;
  final ValueChanged<String> onTap;

  const _Categories({required this.catalog, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const categories = ['city', 'heritage', 'ski', 'beach', 'nature'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(context.t('home.categories')),
        LayoutBuilder(builder: (context, constraints) {
          final cols = constraints.maxWidth >= 760 ? 5 : (constraints.maxWidth >= 480 ? 3 : 2);
          final width = (constraints.maxWidth - 12 * (cols - 1)) / cols;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final category in categories)
                SizedBox(
                  width: width,
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => onTap(category),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                        child: Column(children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: const BoxDecoration(gradient: Brand.accent, shape: BoxShape.circle),
                            child: Icon(categoryIcon(category), color: Colors.white, size: 26),
                          ),
                          const SizedBox(height: 10),
                          Text(context.category(category),
                              textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('${catalog.inCategory(category).length}',
                              style: TextStyle(color: context.colors.muted, fontSize: 12)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }
}

class _Destinations extends StatelessWidget {
  final Catalog catalog;
  final ValueChanged<String> onTap;

  const _Destinations({required this.catalog, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final regions = catalog.regions.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(context.t('home.destinations'), subtitle: context.t('home.destinationsSub')),
        LayoutBuilder(builder: (context, constraints) {
          final cols = columnsFor(constraints.maxWidth, min: 230);
          final width = (constraints.maxWidth - 16 * (cols - 1)) / cols;
          return Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final region in regions)
                SizedBox(
                  width: width,
                  height: 230,
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onTap(region),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          NetImage(catalog.coverOf(region)),
                          const DecoratedBox(decoration: BoxDecoration(gradient: Brand.imageFade)),
                          Positioned(
                            left: 18,
                            bottom: 16,
                            right: 18,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.region(region),
                                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white)),
                                Text(context.t('home.hotelsCount', {'n': catalog.hotelsIn(region)}),
                                    style: const TextStyle(color: Color(0xDDFFFFFF))),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }
}

class _Hotels extends StatelessWidget {
  final List<Hotel> hotels;
  final ValueChanged<Hotel> onTap;
  final VoidCallback onSeeAll;

  const _Hotels({required this.hotels, required this.onTap, required this.onSeeAll});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(context.t('home.hotels'),
              subtitle: context.t('home.hotelsSub'),
              trailing: TextButton(onPressed: onSeeAll, child: Text(context.t('home.seeAll')))),
          LayoutBuilder(builder: (context, constraints) {
            final cols = columnsFor(constraints.maxWidth);
            final width = (constraints.maxWidth - 16 * (cols - 1)) / cols;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final hotel in hotels)
                  SizedBox(width: width, child: HotelCard(hotel: hotel, onTap: () => onTap(hotel))),
              ],
            );
          }),
        ],
      );
}

class _Restaurants extends StatelessWidget {
  final List<Restaurant> restaurants;
  final Catalog catalog;
  final VoidCallback onSeeAll;

  const _Restaurants({required this.restaurants, required this.catalog, required this.onSeeAll});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(context.t('home.restaurants'),
              subtitle: context.t('home.restaurantsSub'),
              trailing: TextButton(onPressed: onSeeAll, child: Text(context.t('home.seeAll')))),
          LayoutBuilder(builder: (context, constraints) {
            final cols = columnsFor(constraints.maxWidth);
            final width = (constraints.maxWidth - 16 * (cols - 1)) / cols;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final restaurant in restaurants)
                  SizedBox(
                      width: width,
                      child: RestaurantCard(
                          restaurant: restaurant,
                          hotel: restaurant.hotelId == null ? null : catalog.hotel(restaurant.hotelId!))),
              ],
            );
          }),
        ],
      );
}

class _Promise extends StatelessWidget {
  final VoidCallback onMap;

  const _Promise({required this.onMap});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Brand.deepRed, Brand.red]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 16,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('home.promiseTitle'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 8),
                  Text(context.t('home.promiseBody'),
                      style: const TextStyle(color: Color(0xDDFFFFFF), height: 1.5)),
                ],
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
              onPressed: onMap,
              icon: const Icon(Icons.map_outlined),
              label: Text(context.t('home.viewMap')),
            ),
          ],
        ),
      );
}
