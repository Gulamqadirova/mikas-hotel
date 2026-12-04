import 'package:flutter/material.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/screens/hotel_screen.dart';
import 'package:hotel_app/screens/map_screen.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/widgets/cards.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';

/// Butun O'zbekiston bo'ylab restoranlar; hudud bo'yicha filtr va xaritaga o'tish.
class RestaurantsScreen extends StatefulWidget {
  const RestaurantsScreen({super.key});

  @override
  State<RestaurantsScreen> createState() => _RestaurantsScreenState();
}

class _RestaurantsScreenState extends State<RestaurantsScreen> {
  Future<Catalog>? _catalog;
  String? _region; // null: hamma hududlar

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _catalog ??= AppScope.of(context).api.catalog();
  }

  /// Restorani bor hududlar, nomi bo'yicha tartiblangan.
  List<String> _regionsWith(Catalog catalog) =>
      (catalog.restaurants.map((r) => r.region).toSet().toList()..sort((a, b) => context.region(a).compareTo(context.region(b))));

  @override
  Widget build(BuildContext context) => PageFrame(children: [
        const SizedBox(height: 24),
        ContentWidth(
          child: SectionTitle(
            context.t('rest.title'),
            subtitle: context.t('rest.subtitle'),
            trailing: TextButton.icon(
              onPressed: () => open(context, const MapScreen()),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: Text(context.t('nav.map')),
            ),
          ),
        ),
        ContentWidth(
          child: FutureBuilder<Catalog>(
            future: _catalog,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return MessageBlock.error(context, snapshot.error, onRetry: () => setState(() => _catalog = AppScope.of(context).api.catalog()));
              }
              final catalog = snapshot.data;
              if (catalog == null) return const LoadingBlock();

              final regions = _regionsWith(catalog);
              final shown = [
                for (final restaurant in catalog.restaurants)
                  if (_region == null || restaurant.region == _region) restaurant,
              ]..sort((a, b) => b.rating.compareTo(a.rating));

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    ChoiceChip(
                      label: Text(context.t('rest.all')),
                      selected: _region == null,
                      onSelected: (_) => setState(() => _region = null),
                    ),
                    for (final region in regions)
                      ChoiceChip(
                        label: Text(context.region(region)),
                        selected: _region == region,
                        onSelected: (_) => setState(() => _region = region),
                      ),
                  ]),
                  const SizedBox(height: 18),
                  Text(context.t('rest.count', {'n': shown.length}),
                      style: TextStyle(color: context.colors.muted)),
                  const SizedBox(height: 16),
                  if (shown.isEmpty)
                    MessageBlock(icon: Icons.no_meals_rounded, title: context.t('rest.empty'))
                  else
                    LayoutBuilder(builder: (context, constraints) {
                      final cols = columnsFor(constraints.maxWidth);
                      final width = (constraints.maxWidth - 16 * (cols - 1)) / cols;
                      return Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          for (final restaurant in shown)
                            SizedBox(
                              width: width,
                              child: RestaurantCard(
                                restaurant: restaurant,
                                hotel: restaurant.hotelId == null ? null : catalog.hotel(restaurant.hotelId!),
                                onMap: restaurant.hotelId == null
                                    ? () => open(context, const MapScreen())
                                    : () {
                                        final hotel = catalog.hotel(restaurant.hotelId!);
                                        if (hotel != null) {
                                          open(context, HotelScreen(hotel: hotel, query: SearchQuery.initial()));
                                        } else {
                                          open(context, const MapScreen());
                                        }
                                      },
                              ),
                            ),
                        ],
                      );
                    }),
                ],
              );
            },
          ),
        ),
      ]);
}
