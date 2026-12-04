/// Qidiruv: hudud, turkum (shahar, tarixiy, tog'-chang'i, plyaj, tabiat), sanalar, mehmonlar.
class SearchQuery {
  /// null: butun O'zbekiston.
  final String? region;

  /// null: hamma turkumlar.
  final String? category;
  final DateTime checkIn;
  final DateTime checkOut;
  final int adults;
  final int children;

  const SearchQuery({
    required this.checkIn,
    required this.checkOut,
    this.region,
    this.category,
    this.adults = 2,
    this.children = 0,
  });

  /// Ertadan boshlab 2 tun, 2 kattalar.
  factory SearchQuery.initial({DateTime? today}) {
    final now = today ?? DateTime.now();
    final start = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    return SearchQuery(checkIn: start, checkOut: start.add(const Duration(days: 2)));
  }

  int get nights => nightsBetween(checkIn, checkOut);
  int get guests => adults + children;

  SearchQuery copyWith({
    String? region,
    bool clearRegion = false,
    String? category,
    bool clearCategory = false,
    DateTime? checkIn,
    DateTime? checkOut,
    int? adults,
    int? children,
  }) =>
      SearchQuery(
        region: clearRegion ? null : (region ?? this.region),
        category: clearCategory ? null : (category ?? this.category),
        checkIn: checkIn ?? this.checkIn,
        checkOut: checkOut ?? this.checkOut,
        adults: adults ?? this.adults,
        children: children ?? this.children,
      );
}

int nightsBetween(DateTime checkIn, DateTime checkOut) => DateTime.utc(
        checkOut.year, checkOut.month, checkOut.day)
    .difference(DateTime.utc(checkIn.year, checkIn.month, checkIn.day))
    .inDays;

/// Narx hisobi (EUR da): depozit hozir, qolgani mehmonxonada.
class PriceBreakdown {
  /// Backend dagi depositPerNight bilan bir xil (backend/lib/reservations/src/booking.dart).
  static const depositPerNight = 120;

  final num pricePerNight;
  final int nights;

  const PriceBreakdown(this.pricePerNight, this.nights);

  num get total => pricePerNight * nights;
  num get deposit => depositPerNight * nights;
  num get payAtHotel => total - deposit;
}
