import 'package:flutter/material.dart';
import 'package:hotel_app/core/api.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/my_bookings_screen.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';

/// Bitta bronni boshqarish: tafsilotlar, maxsus so'rov (versiya bilan), bekor qilish.
class BookingDetailsScreen extends StatefulWidget {
  final String reservationId;

  const BookingDetailsScreen({super.key, required this.reservationId});

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  final _request = TextEditingController();
  Reservation? _reservation;
  Offer? _offer;
  String? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reservation == null && _error == null) _load();
  }

  @override
  void dispose() {
    _request.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = AppScope.of(context).api;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reservation = await api.reservation(widget.reservationId);
      final catalog = await api.catalog();
      if (!mounted) return;
      setState(() {
        _reservation = reservation;
        _offer = catalog.offerFor(reservation.room);
        _request.text = reservation.specialRequest ?? '';
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = context.t(error.messageKey));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveRequest() async {
    final reservation = _reservation!;
    final text = _request.text.trim();
    setState(() => _saving = true);
    try {
      await AppScope.of(context).api.editSpecialRequest(reservation.id, text.isEmpty ? null : text, reservation.version);
      if (mounted) showMessage(context, context.t('details.saved'));
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      showMessage(context, context.t(error.messageKey), error: true);
      if (error.title == 'VersionStale') await _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cancel() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('details.cancelTitle')),
        content: Text(context.t('details.cancelBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('common.cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('details.cancelYes')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      await AppScope.of(context).api.cancel(widget.reservationId);
      if (mounted) showMessage(context, context.t('details.cancelled'));
      await _load();
    } on ApiException catch (error) {
      if (mounted) showMessage(context, context.t(error.messageKey), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reservation = _reservation;
    Widget body;
    if (_loading && reservation == null) {
      body = const LoadingBlock();
    } else if (reservation == null) {
      body = MessageBlock(icon: Icons.search_off_rounded, title: _error ?? context.t('details.notFound'), onRetry: _load);
    } else {
      final offer = _offer;
      final phase = reservation.phase(DateTime.now());
      final price = offer == null ? null : PriceBreakdown(offer.room.pricePerNight, reservation.nights);
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (offer != null) NetImage(offer.image, height: 220),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text(offer?.hotel.name ?? reservation.room, style: Theme.of(context).textTheme.headlineSmall),
                  ),
                  Pill(context.t(phaseKey(phase)), color: phaseColor(phase)),
                ]),
                if (offer != null)
                  Text('${context.roomType(offer.room.typeKey)} · ${offer.hotel.address}',
                      style: TextStyle(color: context.colors.muted)),
                const Divider(height: 28),
                PriceLine(context.t('confirm.number'), reservation.id),
                const SizedBox(height: 6),
                PriceLine(context.t('details.guest'), reservation.guestName),
                const SizedBox(height: 6),
                PriceLine(context.t('checkout.email'), reservation.guestEmail),
                if (reservation.guestPhone != null) ...[
                  const SizedBox(height: 6),
                  PriceLine(context.t('details.phone'), reservation.guestPhone!),
                ],
                const Divider(height: 28),
                PriceLine(context.t('hotel.checkIn'), context.longDate(DateTime.parse(reservation.checkIn))),
                const SizedBox(height: 6),
                PriceLine(context.t('hotel.checkOut'), context.longDate(DateTime.parse(reservation.checkOut))),
                const SizedBox(height: 6),
                PriceLine(context.t('details.duration'), context.nights(reservation.nights)),
                const SizedBox(height: 6),
                PriceLine(context.t('search.guests'), context.guests(reservation.adults, reservation.children)),
                const Divider(height: 28),
                PriceLine(context.t('details.deposit'), context.money(reservation.deposit), highlight: true),
                if (price != null) ...[
                  const SizedBox(height: 6),
                  PriceLine(context.t('price.payHotel'), context.money(price.payAtHotel)),
                  const SizedBox(height: 6),
                  PriceLine(context.t('price.total'), context.money(price.total), bold: true),
                ],
              ]),
            ),
          ]),
        ),
        if (reservation.isConfirmed) ...[
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.t('details.request'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(context.t('details.requestSub'), style: TextStyle(color: context.colors.muted)),
                const SizedBox(height: 14),
                TextField(
                  controller: _request,
                  maxLength: 200,
                  maxLines: 3,
                  decoration: InputDecoration(hintText: context.t('checkout.requestHint')),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: PrimaryButton(label: context.t('details.save'), icon: Icons.save_outlined, busy: _saving, onPressed: _saveRequest),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  side: BorderSide(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5))),
              onPressed: _cancel,
              icon: const Icon(Icons.cancel_outlined),
              label: Text(context.t('details.cancelBooking')),
            ),
          ),
        ],
      ]);
    }
    return PageFrame(children: [
      const SizedBox(height: 32),
      ContentWidth(maxWidth: 820, child: body),
    ]);
  }
}
