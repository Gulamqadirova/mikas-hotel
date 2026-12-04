import 'package:flutter/material.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/hotel_screen.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/osm_map.dart';
import 'package:hotel_app/widgets/page.dart';

/// Butun O'zbekiston bo'ylab mehmonxonalar (narx belgisi) va restoranlar (nuqta) bitta xaritada.
/// Mehmonxona belgisini bosish uning kartasini ochadi; yuqoridagi tugmalar qatlamlarni yoqib-o'chiradi.
class MapScreen extends StatefulWidget {
  /// Natijalar sahifasidan kelganda faqat shu mehmonxonalar ko'rsatiladi; aks holda butun katalog.
  final List<Hotel>? initialHotels;

  const MapScreen({super.key, this.initialHotels});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  Future<Catalog>? _catalog;
  bool _showHotels = true;
  bool _showRestaurants = true;
  Hotel? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _catalog ??= AppScope.of(context).api.catalog();
  }

  List<Hotel> _hotels(Catalog catalog) => widget.initialHotels ?? catalog.hotels;

  void _openHotel(Hotel hotel) =>
      open(context, HotelScreen(hotel: hotel, query: SearchQuery.initial()));

  @override
  Widget build(BuildContext context) => PageFrame(children: [
        const SizedBox(height: 24),
        ContentWidth(
          child: SectionTitle(context.t('map.title'), subtitle: context.t('map.subtitle')),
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

              final hotels = _hotels(catalog);
              final restaurants = catalog.restaurants;
              final markers = <MapMarker>[
                if (_showHotels)
                  for (final hotel in hotels)
                    MapMarker(
                      latitude: hotel.latitude,
                      longitude: hotel.longitude,
                      width: 150,
                      child: PriceMarker(
                        label: hotel.priceFrom == null ? hotel.name : context.money(hotel.priceFrom!),
                        selected: _selected?.id == hotel.id,
                        icon: _selected?.id == hotel.id ? Icons.hotel_rounded : null,
                        onTap: () => setState(() => _selected = hotel),
                      ),
                    ),
                if (_showRestaurants)
                  for (final restaurant in restaurants)
                    MapMarker(
                      latitude: restaurant.latitude,
                      longitude: restaurant.longitude,
                      width: 40,
                      height: 38,
                      child: Tooltip(
                        message: restaurant.name,
                        child: const _RestaurantDot(),
                      ),
                    ),
              ];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    FilterChip(
                      avatar: Icon(Icons.hotel_rounded, size: 18, color: _showHotels ? Colors.white : context.colors.muted),
                      label: Text(context.t('map.hotels')),
                      selected: _showHotels,
                      showCheckmark: false,
                      selectedColor: Brand.red,
                      labelStyle: TextStyle(color: _showHotels ? Colors.white : context.colors.text),
                      onSelected: (value) => setState(() => _showHotels = value),
                    ),
                    FilterChip(
                      avatar: Icon(Icons.restaurant_rounded, size: 18, color: _showRestaurants ? Colors.white : context.colors.muted),
                      label: Text(context.t('map.restaurants')),
                      selected: _showRestaurants,
                      showCheckmark: false,
                      selectedColor: const Color(0xFF145C3A),
                      labelStyle: TextStyle(color: _showRestaurants ? Colors.white : context.colors.text),
                      onSelected: (value) => setState(() => _showRestaurants = value),
                    ),
                    const Spacer(),
                    Text(
                      context.t('map.count', {
                        'hotels': _showHotels ? hotels.length : 0,
                        'rest': _showRestaurants ? restaurants.length : 0,
                      }),
                      style: TextStyle(color: context.colors.muted),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  if (markers.isEmpty)
                    MessageBlock(icon: Icons.layers_clear_rounded, title: context.t('map.empty'))
                  else
                    OsmMap(markers: markers, height: 560),
                  if (_selected != null) ...[
                    const SizedBox(height: 16),
                    _SelectedHotelCard(hotel: _selected!, onOpen: () => _openHotel(_selected!)),
                  ],
                ],
              );
            },
          ),
        ),
      ]);
}

/// Xaritada tanlangan mehmonxonaning qisqa kartasi.
class _SelectedHotelCard extends StatelessWidget {
  final Hotel hotel;
  final VoidCallback onOpen;

  const _SelectedHotelCard({required this.hotel, required this.onOpen});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Row(children: [
            NetImage(hotel.cover, width: 130, height: 120),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(children: [
                      Stars(hotel.stars, size: 13),
                      const Spacer(),
                      if (hotel.priceFrom != null)
                        Text('${context.t('card.from')} ${context.money(hotel.priceFrom!)}',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 6),
                    Text(hotel.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(Icons.location_on_outlined, size: 14, color: context.colors.muted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(context.city(hotel.city),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.colors.muted)),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(context.t('map.openHotel'),
                          style: TextStyle(color: context.colors.accentText, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
          ]),
        ),
      );
}

class _RestaurantDot extends StatelessWidget {
  const _RestaurantDot();

  @override
  Widget build(BuildContext context) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xFF145C3A),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
        ),
        child: const Icon(Icons.restaurant_rounded, color: Colors.white, size: 16),
      );
}
