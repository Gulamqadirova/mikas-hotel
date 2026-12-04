import 'package:flutter/material.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/map_screen.dart';
import 'package:hotel_app/screens/room_screen.dart';
import 'package:hotel_app/widgets/cards.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';
import 'package:hotel_app/widgets/search_panel.dart';

enum SortBy { recommended, priceLow, priceHigh, rating }

extension on SortBy {
  String get key => switch (this) {
        SortBy.recommended => 'results.sort.recommended',
        SortBy.priceLow => 'results.sort.priceLow',
        SortBy.priceHigh => 'results.sort.priceHigh',
        SortBy.rating => 'results.sort.rating',
      };
}

/// Qidiruv natijalari: tanlangan sanalarda bo'sh va mehmonlar soniga mos xonalar.
class ResultsScreen extends StatefulWidget {
  final SearchQuery query;

  const ResultsScreen({super.key, required this.query});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _Results {
  final Catalog catalog;
  final Set<String> free;

  const _Results(this.catalog, this.free);
}

class _ResultsScreenState extends State<ResultsScreen> {
  late SearchQuery _query = widget.query;
  Future<_Results>? _results;
  var _sort = SortBy.recommended;
  var _minStars = 0;
  double? _maxPrice;
  StateSetter? _sheet;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _results ??= _load();
  }

  Future<_Results> _load() async {
    final api = AppScope.of(context).api;
    final catalog = await api.catalog();
    final free = await api.availableRooms(_query.checkIn, _query.checkOut);
    return _Results(catalog, free);
  }

  void _search(SearchQuery query) => setState(() {
        _query = query;
        _results = _load();
      });

  void _update(VoidCallback change) {
    setState(change);
    _sheet?.call(() {});
  }

  List<Offer> _offers(_Results results) {
    final offers = <Offer>[
      for (final hotel in results.catalog.hotels)
        if ((_query.region == null || hotel.region == _query.region) &&
            (_query.category == null || hotel.category == _query.category))
          for (final room in hotel.rooms)
            if (results.free.contains(room.number) &&
                room.capacity >= _query.guests &&
                hotel.stars >= _minStars &&
                (_maxPrice == null || room.pricePerNight <= _maxPrice!))
              Offer(hotel, room),
    ];
    int byPrice(Offer a, Offer b) => a.room.pricePerNight.compareTo(b.room.pricePerNight);
    switch (_sort) {
      case SortBy.recommended:
        offers.sort((a, b) => (b.hotel.rating * 100 - b.room.pricePerNight / 10)
            .compareTo(a.hotel.rating * 100 - a.room.pricePerNight / 10));
      case SortBy.priceLow:
        offers.sort(byPrice);
      case SortBy.priceHigh:
        offers.sort((a, b) => byPrice(b, a));
      case SortBy.rating:
        offers.sort((a, b) => b.hotel.rating.compareTo(a.hotel.rating));
    }
    return offers;
  }

  double _highestPrice(Catalog catalog) => catalog.hotels
      .expand((hotel) => hotel.rooms)
      .fold<double>(150, (max, room) => room.pricePerNight > max ? room.pricePerNight.toDouble() : max);

  Widget _filters(Catalog catalog) {
    final highest = _highestPrice(catalog);
    final maxPrice = (_maxPrice ?? highest).clamp(150.0, highest);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('results.sort'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            DropdownButtonFormField<SortBy>(
              key: ValueKey(_sort),
              initialValue: _sort,
              dropdownColor: context.colors.surfaceHigh,
              items: [for (final sort in SortBy.values) DropdownMenuItem(value: sort, child: Text(context.t(sort.key)))],
              onChanged: (value) => _update(() => _sort = value ?? _sort),
            ),
            const Divider(),
            Text(context.t('results.stars'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final stars in [0, 4, 5])
                ChoiceChip(
                  label: Text(stars == 0 ? context.t('results.starsAll') : context.t('results.starsPlus', {'n': stars})),
                  selected: _minStars == stars,
                  onSelected: (_) => _update(() => _minStars = stars),
                ),
            ]),
            const Divider(),
            Text(context.t('results.price'), style: Theme.of(context).textTheme.titleMedium),
            Text(context.t('results.priceUpTo', {'price': context.money(maxPrice)}),
                style: TextStyle(color: context.colors.muted)),
            if (highest > 150)
              Slider(
                min: 150,
                max: highest,
                value: maxPrice,
                divisions: ((highest - 150) / 10).round().clamp(1, 200),
                onChanged: (value) => _update(() => _maxPrice = value),
              ),
            TextButton(
              onPressed: () => _update(() {
                _minStars = 0;
                _maxPrice = null;
                _sort = SortBy.recommended;
              }),
              child: Text(context.t('results.clear')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Results>(
        future: _results,
        builder: (context, snapshot) {
          final results = snapshot.data;
          final wide = isWide(context);
          Widget body;
          if (snapshot.hasError) {
            body = MessageBlock.error(context, snapshot.error, onRetry: () => _search(_query));
          } else if (results == null) {
            body = const LoadingBlock();
          } else {
            final offers = _offers(results);
            final list = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t('results.count', {
                              'region': _query.region == null ? context.t('search.allRegions') : context.region(_query.region!),
                              'n': offers.length,
                            }),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${context.longDate(_query.checkIn)} — ${context.longDate(_query.checkOut)} · '
                            '${context.nights(_query.nights)} · ${context.guests(_query.adults, _query.children)}',
                            style: TextStyle(color: context.colors.muted),
                          ),
                        ],
                      ),
                    ),
                    if (offers.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => open(context, MapScreen(initialHotels: [for (final o in offers) o.hotel])),
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: Text(context.t('results.mapButton')),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                if (!wide)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: OutlinedButton.icon(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => StatefulBuilder(builder: (context, setSheet) {
                          _sheet = setSheet;
                          return SingleChildScrollView(padding: const EdgeInsets.all(16), child: _filters(results.catalog));
                        }),
                      ).then((_) => _sheet = null),
                      icon: const Icon(Icons.tune_rounded),
                      label: Text(context.t('results.filters')),
                    ),
                  ),
                if (offers.isEmpty)
                  MessageBlock(icon: Icons.event_busy_rounded, title: context.t('results.empty.t'), body: context.t('results.empty.b'))
                else
                  for (final offer in offers)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: OfferCard(
                        offer: offer,
                        query: _query,
                        onTap: () => open(context, RoomScreen(offer: offer, query: _query)),
                      ),
                    ),
              ],
            );
            body = wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 290, child: _filters(results.catalog)),
                      const SizedBox(width: 24),
                      Expanded(child: list),
                    ],
                  )
                : list;
          }
          return PageFrame(children: [
            Container(
              color: Brand.deepRed.withValues(alpha: 0.18),
              child: ContentWidth(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: SearchPanel(
                  initial: _query,
                  regions: results?.catalog.regions ?? const [],
                  onSearch: _search,
                  buttonLabelKey: 'search.update',
                ),
              ),
            ),
            const SizedBox(height: 28),
            ContentWidth(child: body),
          ]);
        },
      );
}
