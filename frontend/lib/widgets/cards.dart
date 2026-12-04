import 'package:flutter/material.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/widgets/common.dart';

/// Mehmonxona kartasi: rasm, yulduzlar, hudud, reyting, faollik va "... dan boshlab".
class HotelCard extends StatelessWidget {
  final Hotel hotel;
  final VoidCallback onTap;

  const HotelCard({super.key, required this.hotel, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  NetImage(hotel.cover, height: 180, width: double.infinity),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Pill(context.city(hotel.city), color: Colors.black.withValues(alpha: 0.55), solid: true, icon: Icons.location_on_rounded),
                  ),
                  if (hotel.bookings24h > 0)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Pill(context.t('activity.booked24h', {'n': hotel.bookings24h}),
                          color: Brand.red, solid: true, icon: Icons.local_fire_department_rounded),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Stars(hotel.stars, size: 14),
                      const Spacer(),
                      Icon(categoryIcon(hotel.category), size: 16, color: context.colors.muted),
                    ]),
                    const SizedBox(height: 6),
                    Text(hotel.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        RatingBadge(rating: hotel.rating, reviews: hotel.reviews),
                        const Spacer(),
                        if (hotel.priceFrom != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(context.t('card.from'),
                                  style: TextStyle(color: context.colors.muted, fontSize: 11)),
                              Text(context.money(hotel.priceFrom!),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// Qidiruv natijasi: bitta xona taklifi.
class OfferCard extends StatelessWidget {
  final Offer offer;
  final SearchQuery query;
  final VoidCallback onTap;

  const OfferCard({super.key, required this.offer, required this.query, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final price = PriceBreakdown(offer.room.pricePerNight, query.nights);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final image = NetImage(offer.image, height: wide ? 240 : 190, width: wide ? 280 : double.infinity);
    final details = Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(offer.hotel.name,
                        style: Theme.of(context).textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Row(children: [
                      Stars(offer.hotel.stars, size: 14),
                      const SizedBox(width: 8),
                      Icon(Icons.location_on_outlined, size: 14, color: context.colors.muted),
                      Flexible(
                        child: Text(context.city(offer.hotel.city),
                            style: TextStyle(color: context.colors.muted), overflow: TextOverflow.ellipsis),
                      ),
                    ]),
                  ],
                ),
              ),
              RatingBadge(rating: offer.hotel.rating, reviews: offer.hotel.reviews, compact: !wide),
            ],
          ),
          const SizedBox(height: 14),
          Text(context.roomType(offer.room.typeKey), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 6),
          Wrap(spacing: 14, runSpacing: 6, children: [
            _Fact(Icons.bed_outlined, context.beds(offer.room.beds)),
            _Fact(Icons.square_foot_rounded, '${offer.room.sizeM2} m²'),
            _Fact(Icons.person_outline_rounded, context.t('unit.guestsUpTo', {'n': offer.room.capacity})),
          ]),
          const SizedBox(height: 12),
          if (offer.hotel.bookings24h > 0 || offer.hotel.lastBookedAt != null)
            ActivityPills(
              occupiedTonight: offer.hotel.occupiedTonight,
              totalRooms: offer.hotel.rooms.length,
              bookings24h: offer.hotel.bookings24h,
              lastBookedAt: offer.hotel.lastBookedAt,
            ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pill(context.t('offer.available'), icon: Icons.check_rounded),
                    const SizedBox(height: 6),
                    Text(context.t('offer.depositNow', {'price': context.money(price.deposit)}),
                        style: TextStyle(color: context.colors.muted, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${context.nights(query.nights)} · ${context.guests(query.adults, query.children)}',
                      style: TextStyle(color: context.colors.muted, fontSize: 12)),
                  Text(context.money(price.total),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text('${context.money(offer.room.pricePerNight)} ${context.t('unit.perNight')}',
                      style: TextStyle(color: context.colors.muted, fontSize: 12)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: PrimaryButton(label: context.t('offer.view'), icon: Icons.chevron_right_rounded, onPressed: onTap),
          ),
        ],
      ),
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [image, Expanded(child: details)])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [image, details]),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Fact(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: context.colors.muted),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: context.colors.muted)),
        ],
      );
}

/// Restoran kartasi.
class RestaurantCard extends StatelessWidget {
  final Restaurant restaurant;
  final Hotel? hotel;
  final VoidCallback? onMap;

  const RestaurantCard({super.key, required this.restaurant, this.hotel, this.onMap});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(children: [
              NetImage(restaurant.image, height: 160, width: double.infinity),
              Positioned(
                top: 10,
                left: 10,
                child: Pill(context.cuisine(restaurant.cuisine), color: Colors.black.withValues(alpha: 0.55), solid: true),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: Pill('€' * restaurant.priceLevel, color: Brand.gold, solid: true),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(restaurant.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Row(children: [
                    RatingBadge(rating: restaurant.rating, reviews: restaurant.reviews, compact: true),
                    const SizedBox(width: 8),
                    Icon(Icons.schedule_rounded, size: 14, color: context.colors.muted),
                    const SizedBox(width: 4),
                    Text(restaurant.openingHours, style: TextStyle(color: context.colors.muted, fontSize: 12)),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(Icons.location_on_outlined, size: 14, color: context.colors.muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                          hotel != null
                              ? context.t('rest.inHotel', {'hotel': hotel!.name})
                              : '${context.city(restaurant.city)} · ${restaurant.address}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.colors.muted, fontSize: 12)),
                    ),
                  ]),
                  if (onMap != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: onMap,
                        icon: const Icon(Icons.map_outlined, size: 16),
                        label: Text(context.t('rest.openMap')),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
}

/// Rasmlar galereyasi: varaqlash, o'qlar, kichik rasmlar.
class Gallery extends StatefulWidget {
  final List<String> images;
  final double height;

  const Gallery({super.key, required this.images, this.height = 420});

  @override
  State<Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<Gallery> {
  final _controller = PageController();
  var _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int index) =>
      _controller.animateToPage(index, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final images = widget.images.isEmpty ? [''] : widget.images;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _controller,
                  itemCount: images.length,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) => NetImage(images[index], width: double.infinity),
                ),
                if (images.length > 1) ...[
                  Positioned(
                    left: 12,
                    top: 0,
                    bottom: 0,
                    child: Center(child: _Arrow(Icons.chevron_left_rounded, _index > 0 ? () => _go(_index - 1) : null)),
                  ),
                  Positioned(
                    right: 12,
                    top: 0,
                    bottom: 0,
                    child: Center(
                        child: _Arrow(Icons.chevron_right_rounded, _index < images.length - 1 ? () => _go(_index + 1) : null)),
                  ),
                  Positioned(
                      right: 16,
                      bottom: 14,
                      child: Pill('${_index + 1} / ${images.length}', color: Colors.black.withValues(alpha: 0.6), solid: true)),
                ],
              ],
            ),
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 70,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) => GestureDetector(
                onTap: () => _go(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: index == _index ? Brand.brightRed : Colors.transparent, width: 2),
                  ),
                  child: NetImage(images[index], width: 104, height: 62, radius: BorderRadius.circular(9)),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Arrow extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _Arrow(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null ? 0 : 1,
        child: Material(
          color: Colors.black54,
          shape: const CircleBorder(),
          child: IconButton(onPressed: onTap, icon: Icon(icon, color: Colors.white)),
        ),
      );
}
