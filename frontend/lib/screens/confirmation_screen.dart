import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/booking_details_screen.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';

/// Bron tasdiqlandi.
class ConfirmationScreen extends StatelessWidget {
  final String reservationId;
  final Offer offer;
  final SearchQuery query;
  final String guestName;
  final String email;
  final String cardLabel;
  final bool specialRequestSaved;

  const ConfirmationScreen({
    super.key,
    required this.reservationId,
    required this.offer,
    required this.query,
    required this.guestName,
    required this.email,
    required this.cardLabel,
    this.specialRequestSaved = true,
  });

  @override
  Widget build(BuildContext context) {
    final price = PriceBreakdown(offer.room.pricePerNight, query.nights);
    return PageFrame(children: [
      const SizedBox(height: 40),
      ContentWidth(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF0E3B26), Color(0xFF145C3A)]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(children: [
                const Icon(Icons.check_circle_rounded, size: 64, color: Colors.white),
                const SizedBox(height: 12),
                Text(context.t('confirm.title', {'name': guestName}),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white)),
                const SizedBox(height: 8),
                Text(context.t('confirm.emailSent', {'email': email}),
                    textAlign: TextAlign.center, style: const TextStyle(color: Color(0xDDFFFFFF))),
                const SizedBox(height: 18),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: reservationId));
                    showMessage(context, context.t('confirm.copied'));
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${context.t('confirm.number')}: ', style: const TextStyle(color: Color(0xDDFFFFFF))),
                      Text(reservationId,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
                      const SizedBox(width: 10),
                      const Icon(Icons.copy_rounded, size: 18, color: Colors.white),
                    ]),
                  ),
                ),
              ]),
            ),
            if (!specialRequestSaved)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Pill(context.t('confirm.requestFailed'), color: Brand.gold, icon: Icons.info_outline_rounded),
              ),
            const SizedBox(height: 20),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                NetImage(offer.image, height: 200),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(offer.hotel.name, style: Theme.of(context).textTheme.titleLarge),
                    Text('${context.roomType(offer.room.typeKey)} · ${offer.hotel.address}',
                        style: TextStyle(color: context.colors.muted)),
                    const Divider(height: 28),
                    PriceLine(context.t('hotel.checkIn'), '${context.longDate(query.checkIn)}, ${offer.hotel.checkInTime}'),
                    const SizedBox(height: 6),
                    PriceLine(context.t('hotel.checkOut'), '${context.longDate(query.checkOut)}, ${offer.hotel.checkOutTime}'),
                    const SizedBox(height: 6),
                    PriceLine(context.t('search.guests'), context.guests(query.adults, query.children)),
                    const Divider(height: 28),
                    PriceLine(context.t('confirm.paidWith', {'card': cardLabel}), context.money(price.deposit), highlight: true),
                    const SizedBox(height: 6),
                    PriceLine(context.t('price.payHotel'), context.money(price.payAtHotel)),
                    const SizedBox(height: 6),
                    PriceLine(context.t('price.total'), context.money(price.total), bold: true),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
              PrimaryButton(
                label: context.t('confirm.manage'),
                icon: Icons.receipt_long_rounded,
                onPressed: () => open(context, BookingDetailsScreen(reservationId: reservationId)),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                icon: const Icon(Icons.home_outlined),
                label: Text(context.t('confirm.home')),
              ),
            ]),
          ],
        ),
      ),
    ]);
  }
}
