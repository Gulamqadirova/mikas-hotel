import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';

/// Xaritadagi belgi: koordinata va uning ustida chiziladigan vidjet (pastki markazi nuqtaga tushadi).
class MapMarker {
  final double latitude;
  final double longitude;
  final Widget child;
  final double width;
  final double height;

  const MapMarker({
    required this.latitude,
    required this.longitude,
    required this.child,
    this.width = 120,
    this.height = 44,
  });
}

/// Paketsiz OpenStreetMap xaritasi: CARTO plitkalari (OSM ma'lumotlari), sudrash, g'ildirak va +/− bilan
/// kattalashtirish, belgilar. Boshida hamma belgilar ko'rinadigan masshtab tanlanadi.
class OsmMap extends StatefulWidget {
  final List<MapMarker> markers;
  final double height;
  final int maxInitialZoom;

  const OsmMap({super.key, required this.markers, this.height = 420, this.maxInitialZoom = 14});

  @override
  State<OsmMap> createState() => _OsmMapState();
}

class _OsmMapState extends State<OsmMap> {
  static const _tile = 256.0;
  static const _minZoom = 3;
  static const _maxZoom = 18;

  int? _zoom;
  // Markaz, joriy masshtabdagi "dunyo pikseli" da.
  Offset _center = Offset.zero;
  double _scaleStart = 1;
  int _zoomAtScaleStart = 0;

  static double _worldSize(int zoom) => _tile * math.pow(2, zoom);

  static Offset project(double lat, double lng, int zoom) {
    final size = _worldSize(zoom);
    final sin = math.sin(lat * math.pi / 180).clamp(-0.9999, 0.9999);
    final x = (lng + 180) / 360 * size;
    final y = (0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * size;
    return Offset(x, y);
  }

  @override
  void didUpdateWidget(OsmMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.markers.length != widget.markers.length) _zoom = null; // yangi belgilar: qayta moslash
  }

  /// Hamma belgilar sig'adigan eng katta masshtab va ularning markazi.
  void _fit(Size size) {
    final markers = widget.markers;
    if (markers.isEmpty) {
      _zoom = 6;
      _center = project(41.3, 64.6, 6); // O'zbekiston
      return;
    }
    for (var zoom = widget.maxInitialZoom; zoom >= _minZoom; zoom--) {
      final points = [for (final m in markers) project(m.latitude, m.longitude, zoom)];
      final minX = points.map((p) => p.dx).reduce(math.min);
      final maxX = points.map((p) => p.dx).reduce(math.max);
      final minY = points.map((p) => p.dy).reduce(math.min);
      final maxY = points.map((p) => p.dy).reduce(math.max);
      if (maxX - minX <= size.width - 140 && maxY - minY <= size.height - 110 || zoom == _minZoom) {
        _zoom = zoom;
        _center = Offset((minX + maxX) / 2, (minY + maxY) / 2 - 20);
        return;
      }
    }
  }

  void _setZoom(int zoom, {Offset? focus, Size? size}) {
    final next = zoom.clamp(_minZoom, _maxZoom);
    final current = _zoom!;
    if (next == current) return;
    final factor = math.pow(2, next - current).toDouble();
    setState(() {
      if (focus != null && size != null) {
        // Kursor ostidagi nuqta joyida qoladi.
        final pointer = _center + focus - Offset(size.width / 2, size.height / 2);
        _center = pointer * factor - (focus - Offset(size.width / 2, size.height / 2));
      } else {
        _center = _center * factor;
      }
      _zoom = next;
    });
  }

  /// Bitta xarita plitkasi. OpenStreetMap standart plitkalari — API kalit kerak emas.
  /// Tungi rejimda ranglarni invert qilib, 180° hue bilan tabiiy ko'rinishga qaytaramiz.
  Widget _tileImage(int zoom, int x, int y, bool dark) {
    final image = Image.network(
      'https://tile.openstreetmap.org/$zoom/$x/$y.png',
      gaplessPlayback: true,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stack) => const SizedBox.shrink(),
    );
    if (!dark) return image;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(_hueRotate180),
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(_invert),
        child: image,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: LayoutBuilder(builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          if (_zoom == null) _fit(size);
          final zoom = _zoom!;
          final topLeft = _center - Offset(size.width / 2, size.height / 2);
          final tiles = 1 << zoom;
          final first = Offset((topLeft.dx / _tile).floorToDouble(), (topLeft.dy / _tile).floorToDouble());
          final last = Offset(((topLeft.dx + size.width) / _tile).floorToDouble(),
              ((topLeft.dy + size.height) / _tile).floorToDouble());
          final children = <Widget>[];
          for (var ty = first.dy.toInt(); ty <= last.dy.toInt(); ty++) {
            if (ty < 0 || ty >= tiles) continue;
            for (var tx = first.dx.toInt(); tx <= last.dx.toInt(); tx++) {
              final x = ((tx % tiles) + tiles) % tiles;
              children.add(Positioned(
                left: tx * _tile - topLeft.dx,
                top: ty * _tile - topLeft.dy,
                width: _tile,
                height: _tile,
                child: _tileImage(zoom, x, ty, dark),
              ));
            }
          }
          for (final marker in widget.markers) {
            final point = project(marker.latitude, marker.longitude, zoom) - topLeft;
            if (point.dx < -marker.width || point.dx > size.width + marker.width) continue;
            if (point.dy < -marker.height || point.dy > size.height + marker.height) continue;
            children.add(Positioned(
              left: point.dx - marker.width / 2,
              top: point.dy - marker.height,
              width: marker.width,
              height: marker.height,
              child: marker.child,
            ));
          }
          return Listener(
            onPointerSignal: (event) {
              if (event is PointerScrollEvent) {
                _setZoom(zoom + (event.scrollDelta.dy < 0 ? 1 : -1), focus: event.localPosition, size: size);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (details) {
                _scaleStart = 1;
                _zoomAtScaleStart = zoom;
              },
              onScaleUpdate: (details) {
                if (details.pointerCount > 1 && (details.scale / _scaleStart > 1.6 || details.scale / _scaleStart < 0.6)) {
                  final step = details.scale / _scaleStart > 1 ? 1 : -1;
                  _scaleStart = details.scale;
                  _setZoom(_zoomAtScaleStart + step, focus: details.localFocalPoint, size: size);
                  _zoomAtScaleStart = _zoom!;
                  return;
                }
                setState(() => _center -= details.focalPointDelta);
              },
              child: Stack(children: [
                Positioned.fill(child: ColoredBox(color: dark ? const Color(0xFF1B1B1F) : const Color(0xFFEDE6E0))),
                ...children,
                Positioned(
                  right: 12,
                  top: 12,
                  child: Column(children: [
                    _ZoomButton(Icons.add, () => _setZoom(zoom + 1)),
                    const SizedBox(height: 6),
                    _ZoomButton(Icons.remove, () => _setZoom(zoom - 1)),
                    const SizedBox(height: 6),
                    _ZoomButton(Icons.center_focus_strong_rounded, () => setState(() => _zoom = null)),
                  ]),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    color: Colors.black.withValues(alpha: 0.45),
                    child: Text(context.t('map.attribution'),
                        style: const TextStyle(color: Colors.white, fontSize: 10)),
                  ),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ZoomButton(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
        color: context.colors.surface,
        elevation: 2,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 20, color: context.colors.text)),
        ),
      );
}

/// Xaritadagi narx belgisi: "2 145 000 so'm" va pastda uchli dumcha.
class PriceMarker extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;

  const PriceMarker({super.key, required this.label, required this.onTap, this.selected = false, this.icon});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  gradient: selected ? null : Brand.accent,
                  color: selected ? Colors.black : null,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Icon(icon, size: 13, color: Colors.white), const SizedBox(width: 4)],
                  Flexible(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                ]),
              ),
            ),
            CustomPaint(size: const Size(10, 6), painter: _Tail(selected ? Colors.black : Brand.red)),
          ],
        ),
      );
}

class _Tail extends CustomPainter {
  final Color color;

  _Tail(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Tail oldDelegate) => oldDelegate.color != color;
}

/// Ranglarni teskari qiladi (tungi xarita uchun birinchi qadam).
const List<double> _invert = <double>[
  -1, 0, 0, 0, 255, //
  0, -1, 0, 0, 255, //
  0, 0, -1, 0, 255, //
  0, 0, 0, 1, 0, //
];

/// 180° hue aylanishi (invertdan keyin ranglarni tabiiy holatga yaqinlashtiradi).
const List<double> _hueRotate180 = <double>[
  -0.574, 1.430, 0.144, 0, 0, //
  0.426, 0.430, 0.144, 0, 0, //
  0.426, 1.430, -0.856, 0, 0, //
  0, 0, 0, 1, 0, //
];
