import 'package:flutter/material.dart';
import 'package:hotel_app/core/api.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/checkout_screen.dart';
import 'package:hotel_app/widgets/cards.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';
import 'package:hotel_app/widgets/search_panel.dart';

/// Xona sahifasi: galereya, tafsilotlar, qoidalar va bron qutisi.
class RoomScreen extends StatefulWidget {
  final Offer offer;
  final SearchQuery query;

  const RoomScreen({super.key, required this.offer, required this.query});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  late SearchQuery _query = widget.query;
  var _checking = false;

  Future<void> _changeDates() async {
    final picked = await pickStay(context, _query.checkIn, _query.checkOut);
    if (picked != null) setState(() => _query = _query.copyWith(checkIn: picked.start, checkOut: picked.end));
  }

  Future<void> _changeGuests() async {
    final picked = await pickGuests(context, _query.adults, _query.children);
    if (picked != null) setState(() => _query = _query.copyWith(adults: picked.$1, children: picked.$2));
  }

  Future<void> _reserve() async {
    final room = widget.offer.room;
    if (_query.guests > room.capacity) {
      showMessage(context, context.t('err.TooManyGuests'), error: true);
      return;
    }
    setState(() => _checking = true);
    try {
      final free = await AppScope.of(context).api.availableRooms(_query.checkIn, _query.checkOut);
      if (!mounted) return;
      if (!free.contains(room.number)) {
        showMessage(context, context.t('room.unavailable'), error: true);
        return;
      }
      await open(context, CheckoutScreen(offer: widget.offer, query: _query));
    } on ApiException catch (error) {
      if (mounted) showMessage(context, context.t(error.messageKey), error: true);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hotel = widget.offer.hotel;
    final room = widget.offer.room;
    final wide = isWide(context);
    final price = PriceBreakdown(room.pricePerNight, _query.nights);

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Stars(hotel.stars, size: 14),
          const SizedBox(width: 10),
          Flexible(child: Text(hotel.name, style: TextStyle(color: context.colors.muted))),
        ]),
        const SizedBox(height: 8),
        Text(context.roomType(room.typeKey), style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Row(children: [
          Icon(Icons.location_on_outlined, size: 18, color: context.colors.accentText),
          const SizedBox(width: 6),
          Expanded(child: Text(hotel.address, style: TextStyle(color: context.colors.muted))),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _FactBox(Icons.square_foot_rounded, '${room.sizeM2} m²', context.t('room.size')),
          _FactBox(Icons.bed_outlined, context.beds(room.beds), context.t('room.bed')),
          _FactBox(Icons.people_alt_outlined, context.t('unit.guestsUpTo', {'n': room.capacity}), context.t('room.capacity')),
          _FactBox(Icons.star_outline_rounded, '${hotel.rating.toStringAsFixed(1)} / 10', context.ratingWord(hotel.rating)),
        ]),
        const SizedBox(height: 24),
        Text(context.t('room.aboutRoom'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Text(hotel.describe(context.lang.name), style: const TextStyle(height: 1.6, fontSize: 15)),
        const SizedBox(height: 24),
        Text(context.t('room.inRoom'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 14),
        Wrap(spacing: 24, runSpacing: 14, children: [
          for (final amenity in room.amenities) SizedBox(width: 220, child: AmenityTile(amenity)),
        ]),
        const SizedBox(height: 24),
        Text(context.t('room.inHotel'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 14),
        Wrap(spacing: 24, runSpacing: 14, children: [
          for (final amenity in hotel.amenities) SizedBox(width: 220, child: AmenityTile(amenity)),
        ]),
        const SizedBox(height: 24),
        Text(context.t('room.rules'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        _Rule(Icons.login_rounded, context.t('hotel.checkIn'), hotel.checkInTime),
        _Rule(Icons.logout_rounded, context.t('hotel.checkOut'), hotel.checkOutTime),
        _Rule(Icons.credit_card_rounded, context.t('details.deposit'), context.t('room.rule.deposit')),
        _Rule(Icons.event_busy_rounded, context.t('info.cancellation.title'), context.t('room.rule.cancel')),
        _Rule(Icons.smoke_free_rounded, '', context.t('room.rule.smoke')),
      ],
    );

    final box = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Flexible(
                child: Text(context.money(room.pricePerNight),
                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              ),
              Text(' ${context.t('unit.perNight')}', style: TextStyle(color: context.colors.muted)),
            ]),
            const SizedBox(height: 16),
            _BoxField(
              icon: Icons.calendar_month_outlined,
              label: context.t('search.dates'),
              value: '${context.shortDate(_query.checkIn)} — ${context.shortDate(_query.checkOut)}',
              onTap: _changeDates,
            ),
            const SizedBox(height: 10),
            _BoxField(
              icon: Icons.people_alt_outlined,
              label: context.t('search.guests'),
              value: context.guests(_query.adults, _query.children),
              onTap: _changeGuests,
            ),
            if (_query.guests > room.capacity)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(context.t('err.TooManyGuests'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const Divider(height: 28),
            PriceLine(context.t('price.line', {'price': context.money(room.pricePerNight), 'nights': context.nights(_query.nights)}),
                context.money(price.total)),
            const SizedBox(height: 6),
            PriceLine(context.t('price.payNow'), context.money(price.deposit), highlight: true),
            const SizedBox(height: 6),
            PriceLine(context.t('price.payHotel'), context.money(price.payAtHotel)),
            const Divider(height: 28),
            PriceLine(context.t('price.total'), context.money(price.total), bold: true),
            const SizedBox(height: 18),
            PrimaryButton(
              label: context.t('room.book'),
              icon: Icons.lock_outline_rounded,
              busy: _checking,
              expand: true,
              onPressed: _reserve,
            ),
            const SizedBox(height: 10),
            Text(context.t('room.bookNote'),
                textAlign: TextAlign.center, style: TextStyle(color: context.colors.muted, fontSize: 12)),
          ],
        ),
      ),
    );

    return PageFrame(children: [
      const SizedBox(height: 24),
      ContentWidth(child: Gallery(images: [...room.images, ...hotel.images.take(2)], height: wide ? 480 : 260)),
      const SizedBox(height: 28),
      ContentWidth(
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: details),
                const SizedBox(width: 32),
                SizedBox(width: 380, child: box),
              ])
            : Column(children: [box, const SizedBox(height: 24), details]),
      ),
    ]);
  }
}

class _FactBox extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _FactBox(this.icon, this.value, this.label);

  @override
  Widget build(BuildContext context) => Container(
        width: 170,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.colors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: context.colors.accentText),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 2),
            Text(label, style: TextStyle(color: context.colors.muted, fontSize: 12)),
          ],
        ),
      );
}

class _Rule extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _Rule(this.icon, this.title, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: context.colors.muted),
            const SizedBox(width: 12),
            if (title.isNotEmpty)
              SizedBox(width: 110, child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(child: Text(text, style: TextStyle(color: context.colors.muted, height: 1.4))),
          ],
        ),
      );
}

class _BoxField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _BoxField({required this.icon, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.colors.line),
            color: context.colors.surfaceHigh,
          ),
          child: Row(children: [
            Icon(icon, color: context.colors.accentText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: TextStyle(color: context.colors.muted, fontSize: 12)),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
            Icon(Icons.edit_outlined, size: 18, color: context.colors.muted),
          ]),
        ),
      );
}
