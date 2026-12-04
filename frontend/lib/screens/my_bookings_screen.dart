import 'package:flutter/material.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/booking_details_screen.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';

/// "Mening bronlarim": email bo'yicha hamma bronlar.
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _Loaded {
  final List<Reservation> reservations;
  final Catalog catalog;

  const _Loaded(this.reservations, this.catalog);
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final _email = TextEditingController();
  Future<_Loaded>? _loaded;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_email.text.isEmpty) {
      _email.text = context.settings.lastEmail;
      if (_email.text.isNotEmpty) _loaded = _load();
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<_Loaded> _load() async {
    final api = AppScope.of(context).api;
    final email = _email.text.trim().toLowerCase();
    context.settings.lastEmail = email;
    return _Loaded(await api.reservationsOf(email), await api.catalog());
  }

  void _search() {
    if (!_email.text.contains('@')) {
      showMessage(context, context.t('bookings.needEmail'), error: true);
      return;
    }
    setState(() => _loaded = _load());
  }

  @override
  Widget build(BuildContext context) => PageFrame(children: [
        const SizedBox(height: 32),
        ContentWidth(
          maxWidth: 900,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.t('bookings.title'), style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text(context.t('bookings.subtitle'), style: TextStyle(color: context.colors.muted)),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                        labelText: context.t('bookings.emailLabel'), prefixIcon: const Icon(Icons.alternate_email_rounded)),
                  ),
                ),
                const SizedBox(width: 12),
                PrimaryButton(label: context.t('bookings.find'), icon: Icons.search_rounded, onPressed: _search),
              ]),
              const SizedBox(height: 24),
              if (_loaded != null)
                FutureBuilder<_Loaded>(
                  future: _loaded,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return MessageBlock.error(context, snapshot.error, onRetry: _search);
                    final loaded = snapshot.data;
                    if (loaded == null) return const LoadingBlock();
                    if (loaded.reservations.isEmpty) {
                      return MessageBlock(
                          icon: Icons.inbox_outlined, title: context.t('bookings.empty.t'), body: context.t('bookings.empty.b'));
                    }
                    return Column(children: [
                      for (final reservation in loaded.reservations)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: BookingTile(
                            reservation: reservation,
                            offer: loaded.catalog.offerFor(reservation.room),
                            onTap: () async {
                              await open(context, BookingDetailsScreen(reservationId: reservation.id));
                              if (mounted) setState(() => _loaded = _load());
                            },
                          ),
                        ),
                    ]);
                  },
                ),
            ],
          ),
        ),
      ]);
}

Color phaseColor(StayPhase phase) => switch (phase) {
      StayPhase.inStay => Brand.info,
      StayPhase.upcoming => Brand.success,
      StayPhase.pending => Brand.gold,
      StayPhase.completed => const Color(0xFF8A8A8A),
      StayPhase.cancelled => const Color(0xFF8A8A8A),
    };

String phaseKey(StayPhase phase) => switch (phase) {
      StayPhase.upcoming => 'phase.upcoming',
      StayPhase.inStay => 'phase.inStay',
      StayPhase.completed => 'phase.completed',
      StayPhase.cancelled => 'phase.cancelled',
      StayPhase.pending => 'phase.pending',
    };

class BookingTile extends StatelessWidget {
  final Reservation reservation;
  final Offer? offer;
  final VoidCallback onTap;

  const BookingTile({super.key, required this.reservation, required this.offer, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final phase = reservation.phase(DateTime.now());
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(children: [
          NetImage(offer?.image ?? '', width: 130, height: 124),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(offer?.hotel.name ?? reservation.room,
                        style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                  ),
                  Pill(context.t(phaseKey(phase)), color: phaseColor(phase)),
                ]),
                const SizedBox(height: 4),
                Text('${offer == null ? reservation.room : context.roomType(offer!.room.typeKey)} · ${reservation.id}',
                    style: TextStyle(color: context.colors.muted)),
                const SizedBox(height: 8),
                Text(
                  '${context.shortDate(DateTime.parse(reservation.checkIn))} — ${context.shortDate(DateTime.parse(reservation.checkOut))}'
                  ' · ${context.nights(reservation.nights)} · ${context.guests(reservation.adults, reservation.children)}',
                ),
              ]),
            ),
          ),
          Padding(padding: const EdgeInsets.only(right: 12), child: Icon(Icons.chevron_right_rounded, color: context.colors.muted)),
        ]),
      ),
    );
  }
}
