import 'package:flutter/material.dart';
import 'package:hotel_app/core/api.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';

/// Kontentni markazda, ko'pi bilan [maxWidth] kenglikda ushlaydi.
class ContentWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  const ContentWidth({
    super.key,
    required this.child,
    this.maxWidth = 1200,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(padding: padding, child: child),
        ),
      );
}

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

/// Ustunlar soni kenglikka qarab: 4, 2 yoki 1.
int columnsFor(double width, {double min = 260}) =>
    width >= min * 4 + 48 ? 4 : (width >= min * 2 + 16 ? 2 : 1);

/// Tarmoqdagi rasm: yuklanayotganda gradient, xato bo'lsa brend fon va belgi.
class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? height;
  final double? width;
  final BorderRadius? radius;

  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.height, this.width, this.radius});

  Widget _placeholder(BuildContext context, {bool failed = false}) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [context.colors.surfaceHigh, Brand.deepRed],
          ),
        ),
        child: Center(
          child: Icon(failed ? Icons.hotel_rounded : Icons.image_outlined, color: Colors.white38, size: 40),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final image = url.isEmpty
        ? _placeholder(context, failed: true)
        : Image.network(
            url,
            fit: fit,
            height: height,
            width: width,
            loadingBuilder: (context, child, progress) => progress == null ? child : _placeholder(context),
            errorBuilder: (context, error, stack) => _placeholder(context, failed: true),
          );
    final sized = SizedBox(height: height, width: width, child: image);
    return radius == null ? sized : ClipRRect(borderRadius: radius!, child: sized);
  }
}

class Stars extends StatelessWidget {
  final int count;
  final double size;

  const Stars(this.count, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < count; i++) Icon(Icons.star_rounded, color: Brand.gold, size: size)],
      );
}

/// "9.1 Ajoyib · 1 384 sharh".
class RatingBadge extends StatelessWidget {
  final num rating;
  final int reviews;
  final bool compact;

  const RatingBadge({super.key, required this.rating, required this.reviews, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: const BoxDecoration(
        gradient: Brand.accent,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(8),
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
      ),
      child: Text(rating.toStringAsFixed(1),
          style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
    );
    if (compact) return badge;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.ratingWord(rating), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(context.t('unit.reviews', {'n': reviews}),
                style: TextStyle(color: context.colors.muted, fontSize: 12)),
          ],
        ),
      ],
    );
  }
}

/// Qizil gradientli asosiy tugma.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final bool expand;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final text = Text(label,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 15));
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: Brand.accent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Brand.red.withValues(alpha: 0.30), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  else if (icon != null)
                    Icon(icon, size: 20, color: Colors.white),
                  if (busy || icon != null) const SizedBox(width: 10),
                  // Flexible faqat kenglik cheklangan bo'lsa (expand): aks holda Row ichidagi tugma yiqiladi.
                  if (expand) Flexible(child: text) else text,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SectionTitle(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(subtitle!, style: TextStyle(color: context.colors.muted)),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// Qulaylik kalitiga mos belgi.
IconData amenityIcon(String key) => switch (key) {
      'wifi' => Icons.wifi_rounded,
      'pool' => Icons.pool_rounded,
      'spa' || 'sauna' || 'jacuzzi' => Icons.spa_rounded,
      'gym' => Icons.fitness_center_rounded,
      'restaurant' => Icons.restaurant_rounded,
      'breakfast' => Icons.free_breakfast_rounded,
      'airport_transfer' => Icons.airport_shuttle_rounded,
      'parking' => Icons.local_parking_rounded,
      'reception_24' || 'butler' => Icons.room_service_rounded,
      'ac' => Icons.ac_unit_rounded,
      'tv' => Icons.tv_rounded,
      'minibar' || 'lounge' => Icons.local_bar_rounded,
      'safe' => Icons.lock_rounded,
      'kettle' => Icons.coffee_rounded,
      'bathtub' => Icons.bathtub_rounded,
      'view' => Icons.landscape_rounded,
      'balcony' || 'terrace' || 'courtyard' || 'garden' => Icons.deck_rounded,
      'kids' => Icons.child_friendly_rounded,
      'bike' => Icons.pedal_bike_rounded,
      'tours' => Icons.tour_rounded,
      'desk' => Icons.desk_rounded,
      'bathrobe' => Icons.dry_cleaning_rounded,
      'ski_storage' || 'ski_pass' => Icons.downhill_skiing_rounded,
      'fireplace' => Icons.fireplace_rounded,
      'beach' => Icons.beach_access_rounded,
      'boat' => Icons.directions_boat_rounded,
      'kitchen' => Icons.kitchen_rounded,
      'camel' => Icons.terrain_rounded,
      _ => Icons.check_circle_outline_rounded,
    };

IconData categoryIcon(String key) => switch (key) {
      'city' => Icons.location_city_rounded,
      'heritage' => Icons.account_balance_rounded,
      'ski' => Icons.downhill_skiing_rounded,
      'beach' => Icons.beach_access_rounded,
      'nature' => Icons.forest_rounded,
      _ => Icons.hotel_rounded,
    };

class AmenityTile extends StatelessWidget {
  final String keyName;

  const AmenityTile(this.keyName, {super.key});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(amenityIcon(keyName), size: 18, color: context.colors.accentText),
          const SizedBox(width: 8),
          Flexible(child: Text(context.amenity(keyName), overflow: TextOverflow.ellipsis)),
        ],
      );
}

/// Kichik belgi: "Bugun 3 marta bron qilindi", "Joylar bor".
class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  final bool solid;

  const Pill(this.text, {super.key, this.color = Brand.success, this.icon, this.solid = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: solid ? color : color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: solid ? 1 : 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: solid ? Colors.white : color), const SizedBox(width: 6)],
            Flexible(
              child: Text(text,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: solid ? Colors.white : color, fontWeight: FontWeight.w600, fontSize: 12)),
            ),
          ],
        ),
      );
}

/// Xato yoki bo'sh holat uchun markaziy blok, ixtiyoriy "Qayta urinish" bilan.
class MessageBlock extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? body;
  final VoidCallback? onRetry;

  const MessageBlock({super.key, required this.icon, required this.title, this.body, this.onRetry});

  /// Xatodan: ApiException bo'lsa tarjima qilingan matn.
  factory MessageBlock.error(BuildContext context, Object? error, {VoidCallback? onRetry}) => MessageBlock(
        icon: Icons.cloud_off_rounded,
        title: context.t('common.loadFailed'),
        body: errorText(context, error),
        onRetry: onRetry,
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(icon, size: 48, color: context.colors.accentText),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(body!, textAlign: TextAlign.center, style: TextStyle(color: context.colors.muted)),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                  onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(context.t('common.retry'))),
            ],
          ],
        ),
      );
}

String errorText(BuildContext context, Object? error) =>
    error is ApiException ? context.t(error.messageKey) : '$error';

class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key});

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(64), child: Center(child: CircularProgressIndicator()));
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? const Color(0xFF9A0F24) : null));
}

/// Narx qatori: "2 145 000 so'm × 2 tun ........ 4 290 000 so'm".
class PriceLine extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final bool highlight;

  const PriceLine(this.label, this.value, {super.key, this.bold = false, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final color = highlight ? context.colors.accentText : null;
    final weight = bold || highlight ? FontWeight.w700 : FontWeight.w400;
    final size = bold ? 18.0 : 14.0;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Text(label,
            style: TextStyle(fontWeight: weight, fontSize: size, color: color ?? (bold ? null : context.colors.muted))),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(value,
            textAlign: TextAlign.end, style: TextStyle(fontWeight: weight, fontSize: size, color: color)),
      ),
    ]);
  }
}

/// Mehmonxona faolligi: "Bugun band: 2 ta xona", "24 soatda 3 marta bron qilindi", "Oxirgi bron: ...".
class ActivityPills extends StatelessWidget {
  final int occupiedTonight;
  final int totalRooms;
  final int bookings24h;
  final DateTime? lastBookedAt;

  const ActivityPills({
    super.key,
    required this.occupiedTonight,
    required this.totalRooms,
    required this.bookings24h,
    required this.lastBookedAt,
  });

  @override
  Widget build(BuildContext context) {
    final last = lastBookedAt;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      if (bookings24h > 0)
        Pill(context.t('activity.booked24h', {'n': bookings24h}),
            color: Brand.red, icon: Icons.local_fire_department_rounded),
      if (occupiedTonight > 0)
        Pill(context.t('activity.occupied', {'n': occupiedTonight, 'total': totalRooms}),
            color: Brand.info, icon: Icons.king_bed_rounded),
      if (last != null)
        Pill(context.t('activity.last', {'ago': context.ago(last)}),
            color: context.colors.muted, icon: Icons.schedule_rounded),
    ]);
  }
}
