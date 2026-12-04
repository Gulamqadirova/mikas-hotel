import 'package:flutter/material.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/room_screen.dart';
import 'package:hotel_app/widgets/cards.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/osm_map.dart';
import 'package:hotel_app/widgets/page.dart';
import 'package:hotel_app/widgets/search_panel.dart';

/// Mehmonxona sahifasi: rasmlar, tavsif, qulayliklar, xarita, xonalar.
class HotelScreen extends StatefulWidget {
  final Hotel hotel;
  final SearchQuery query;

  const HotelScreen({super.key, required this.hotel, required this.query});

  @override
  State<HotelScreen> createState() => _HotelScreenState();
}

class _HotelScreenState extends State<HotelScreen> {
  late SearchQuery _query = widget.query.copyWith(region: widget.hotel.region);
  Future<(Set<String>, Catalog)>? _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load();
  }

  Future<(Set<String>, Catalog)> _load() async {
    final api = AppScope.of(context).api;
    final free = await api.availableRooms(_query.checkIn, _query.checkOut);
    return (free, await api.catalog());
  }

  Future<void> _changeDates() async {
    final picked = await pickStay(context, _query.checkIn, _query.checkOut);
    if (picked == null) return;
    setState(() {
      _query = _query.copyWith(checkIn: picked.start, checkOut: picked.end);
      _data = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hotel = widget.hotel;
    final wide = isWide(context);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [Stars(hotel.stars), const SizedBox(width: 10), Pill(context.category(hotel.category), color: context.colors.muted, icon: categoryIcon(hotel.category))]),
        const SizedBox(height: 10),
        Text(hotel.name, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Row(children: [
          Icon(Icons.location_on_outlined, size: 18, color: context.colors.accentText),
          const SizedBox(width: 6),
          Expanded(child: Text(hotel.address, style: TextStyle(color: context.colors.muted))),
        ]),
        const SizedBox(height: 16),
        RatingBadge(rating: hotel.rating, reviews: hotel.reviews),
        const SizedBox(height: 14),
        ActivityPills(
          occupiedTonight: hotel.occupiedTonight,
          totalRooms: hotel.rooms.length,
          bookings24h: hotel.bookings24h,
          lastBookedAt: hotel.lastBookedAt,
        ),
        const SizedBox(height: 18),
        Text(hotel.describe(context.lang.name), style: const TextStyle(height: 1.6, fontSize: 15)),
        const SizedBox(height: 18),
        Wrap(spacing: 12, runSpacing: 12, children: [
          Pill('${context.t('hotel.checkIn')}: ${hotel.checkInTime}', color: context.colors.muted, icon: Icons.login_rounded),
          Pill('${context.t('hotel.checkOut')}: ${hotel.checkOutTime}', color: context.colors.muted, icon: Icons.logout_rounded),
        ]),
      ],
    );
    final amenities = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('hotel.amenities'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 14),
            for (final amenity in hotel.amenities)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: AmenityTile(amenity)),
          ],
        ),
      ),
    );
    return PageFrame(children: [
      const SizedBox(height: 24),
      ContentWidth(child: Gallery(images: hotel.images, height: wide ? 460 : 260)),
      const SizedBox(height: 28),
      ContentWidth(
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: info),
                const SizedBox(width: 28),
                SizedBox(width: 320, child: amenities),
              ])
            : Column(children: [info, const SizedBox(height: 20), amenities]),
      ),
      const SizedBox(height: 32),
      ContentWidth(
        child: SectionTitle(context.t('hotel.rooms'),
            subtitle: context.t('hotel.roomsSub'),
            trailing: OutlinedButton.icon(
              onPressed: _changeDates,
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: Text('${context.shortDate(_query.checkIn)} — ${context.shortDate(_query.checkOut)}'),
            )),
      ),
      ContentWidth(
        child: FutureBuilder<(Set<String>, Catalog)>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return MessageBlock.error(context, snapshot.error, onRetry: () => setState(() => _data = _load()));
            }
            final data = snapshot.data;
            if (data == null) return const LoadingBlock();
            final (free, catalog) = data;
            final nearby = catalog.restaurants
                .where((r) => r.hotelId == hotel.id || r.region == hotel.region)
                .take(6)
                .toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final room in hotel.rooms)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: free.contains(room.number)
                      ? OfferCard(
                          offer: Offer(hotel, room),
                          query: _query,
                          onTap: () => open(context, RoomScreen(offer: Offer(hotel, room), query: _query)),
                        )
                      : _BookedRoom(room: room),
                ),
              const SizedBox(height: 16),
              SectionTitle(context.t('hotel.onMap')),
              OsmMap(
                height: 340,
                markers: [
                  MapMarker(
                    latitude: hotel.latitude,
                    longitude: hotel.longitude,
                    width: 150,
                    child: PriceMarker(
                      label: hotel.name,
                      selected: true,
                      icon: Icons.hotel_rounded,
                      onTap: () {},
                    ),
                  ),
                  for (final restaurant in nearby)
                    MapMarker(
                      latitude: restaurant.latitude,
                      longitude: restaurant.longitude,
                      width: 44,
                      height: 40,
                      child: Tooltip(
                        message: restaurant.name,
                        child: const _Dot(Icons.restaurant_rounded),
                      ),
                    ),
                ],
              ),
              if (nearby.isNotEmpty) ...[
                const SizedBox(height: 28),
                SectionTitle(context.t('hotel.nearby')),
                LayoutBuilder(builder: (context, constraints) {
                  final cols = columnsFor(constraints.maxWidth);
                  final width = (constraints.maxWidth - 16 * (cols - 1)) / cols;
                  return Wrap(spacing: 16, runSpacing: 16, children: [
                    for (final restaurant in nearby)
                      SizedBox(width: width, child: RestaurantCard(restaurant: restaurant, hotel: hotel)),
                  ]);
                }),
              ],
            ]);
          },
        ),
      ),
    ]);
  }
}

class _Dot extends StatelessWidget {
  final IconData icon;

  const _Dot(this.icon);

  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: const Color(0xFF145C3A),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      );
}

class _BookedRoom extends StatelessWidget {
  final Room room;

  const _BookedRoom({required this.room});

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: 0.6,
        child: Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: NetImage(room.images.isEmpty ? '' : room.images.first,
                width: 90, height: 64, radius: BorderRadius.circular(10)),
            title: Text(context.roomType(room.typeKey)),
            subtitle: Text(context.t('hotel.booked')),
            trailing: Pill(context.t('hotel.booked'), color: context.colors.muted, icon: Icons.event_busy_rounded),
          ),
        ),
      );
}
