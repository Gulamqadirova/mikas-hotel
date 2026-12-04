/// Backend javoblaridan yasalgan modellar (GET /hotels, /restaurants, /reservations).
library;

class Room {
  final String number;
  final String type;
  final String hotelId;
  final num pricePerNight;
  final int capacity;
  final String beds;
  final int sizeM2;
  final List<String> amenities;
  final List<String> images;
  final bool occupiedTonight;

  const Room({
    required this.number,
    required this.type,
    required this.hotelId,
    required this.pricePerNight,
    required this.capacity,
    required this.beds,
    required this.sizeM2,
    required this.amenities,
    required this.images,
    this.occupiedTonight = false,
  });

  /// "Courtyard Suite" -> "courtyard_suite": tarjima kaliti.
  String get typeKey => type.trim().toLowerCase().replaceAll(' ', '_');

  factory Room.fromJson(Map<String, dynamic> json) => Room(
        number: json['number'] as String,
        type: json['type'] as String,
        hotelId: json['hotelId'] as String,
        pricePerNight: json['pricePerNight'] as num,
        capacity: json['capacity'] as int,
        beds: json['beds'] as String,
        sizeM2: json['sizeM2'] as int,
        amenities: _strings(json['amenities']),
        images: _strings(json['images']),
        occupiedTonight: json['occupiedTonight'] as bool? ?? false,
      );
}

class Hotel {
  final String id;
  final String name;
  final String region;
  final String city;
  final String category;
  final String address;
  final int stars;
  final num rating;
  final int reviews;
  final Map<String, String> description;
  final List<String> amenities;
  final List<String> images;
  final double latitude;
  final double longitude;
  final String checkInTime;
  final String checkOutTime;
  final num? priceFrom;
  final List<Room> rooms;
  final int occupiedTonight;
  final int bookings24h;
  final DateTime? lastBookedAt;

  const Hotel({
    required this.id,
    required this.name,
    required this.region,
    required this.city,
    required this.category,
    required this.address,
    required this.stars,
    required this.rating,
    required this.reviews,
    required this.description,
    required this.amenities,
    required this.images,
    required this.latitude,
    required this.longitude,
    required this.checkInTime,
    required this.checkOutTime,
    required this.priceFrom,
    required this.rooms,
    this.occupiedTonight = 0,
    this.bookings24h = 0,
    this.lastBookedAt,
  });

  factory Hotel.fromJson(Map<String, dynamic> json) => Hotel(
        id: json['id'] as String,
        name: json['name'] as String,
        region: json['region'] as String,
        city: json['city'] as String,
        category: json['category'] as String,
        address: json['address'] as String,
        stars: json['stars'] as int,
        rating: json['rating'] as num,
        reviews: json['reviews'] as int,
        description: ((json['description'] ?? const <String, dynamic>{}) as Map)
            .map((key, value) => MapEntry(key as String, value as String)),
        amenities: _strings(json['amenities']),
        images: _strings(json['images']),
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        checkInTime: json['checkInTime'] as String? ?? '14:00',
        checkOutTime: json['checkOutTime'] as String? ?? '12:00',
        priceFrom: json['priceFrom'] as num?,
        rooms: [
          for (final room in (json['rooms'] as List? ?? const []))
            Room.fromJson(room as Map<String, dynamic>),
        ],
        occupiedTonight: json['occupiedTonight'] as int? ?? 0,
        bookings24h: json['bookings24h'] as int? ?? 0,
        lastBookedAt: json['lastBookedAt'] == null
            ? null
            : DateTime.parse(json['lastBookedAt'] as String).toLocal(),
      );

  String get cover => images.isEmpty ? '' : images.first;

  /// Tanlangan tildagi tavsif; yo'q bo'lsa inglizcha, keyin o'zbekcha.
  String describe(String lang) => description[lang] ?? description['en'] ?? description['uz'] ?? '';
}

class Restaurant {
  final String id;
  final String name;
  final String region;
  final String city;
  final String cuisine;
  final int priceLevel;
  final num rating;
  final int reviews;
  final String? hotelId;
  final String address;
  final String openingHours;
  final String image;
  final double latitude;
  final double longitude;

  const Restaurant({
    required this.id,
    required this.name,
    required this.region,
    required this.city,
    required this.cuisine,
    required this.priceLevel,
    required this.rating,
    required this.reviews,
    required this.hotelId,
    required this.address,
    required this.openingHours,
    required this.image,
    required this.latitude,
    required this.longitude,
  });

  factory Restaurant.fromJson(Map<String, dynamic> json) => Restaurant(
        id: json['id'] as String,
        name: json['name'] as String,
        region: json['region'] as String,
        city: json['city'] as String,
        cuisine: json['cuisine'] as String,
        priceLevel: json['priceLevel'] as int,
        rating: json['rating'] as num,
        reviews: json['reviews'] as int,
        hotelId: json['hotelId'] as String?,
        address: json['address'] as String,
        openingHours: json['openingHours'] as String,
        image: json['image'] as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
      );
}

/// Bitta xona va u turgan mehmonxona.
class Offer {
  final Hotel hotel;
  final Room room;

  const Offer(this.hotel, this.room);

  String get image => room.images.isEmpty ? hotel.cover : room.images.first;
}

/// Butun katalog: mehmonxonalar va restoranlar.
class Catalog {
  final List<Hotel> hotels;
  final List<Restaurant> restaurants;

  const Catalog(this.hotels, this.restaurants);

  /// Mehmonxonasi bor hududlar, eng ko'p mehmonxonali birinchi.
  List<String> get regions {
    final counts = <String, int>{};
    for (final hotel in hotels) {
      counts[hotel.region] = (counts[hotel.region] ?? 0) + 1;
    }
    return counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  }

  int hotelsIn(String region) => hotels.where((hotel) => hotel.region == region).length;

  String coverOf(String region) =>
      hotels.firstWhere((hotel) => hotel.region == region, orElse: () => hotels.first).cover;

  List<Hotel> inCategory(String category) =>
      hotels.where((hotel) => hotel.category == category).toList();

  Hotel? hotel(String id) {
    for (final hotel in hotels) {
      if (hotel.id == id) return hotel;
    }
    return null;
  }

  Offer? offerFor(String roomNumber) {
    for (final hotel in hotels) {
      for (final room in hotel.rooms) {
        if (room.number == roomNumber) return Offer(hotel, room);
      }
    }
    return null;
  }
}

class Reservation {
  final String id;
  final String room;
  final String checkIn;
  final String checkOut;
  final String status;
  final String? specialRequest;
  final Map<String, int> version;
  final String guestName;
  final String guestEmail;
  final String? guestPhone;
  final int adults;
  final int children;
  final int nights;
  final num deposit;

  const Reservation({
    required this.id,
    required this.room,
    required this.checkIn,
    required this.checkOut,
    required this.status,
    required this.specialRequest,
    required this.version,
    required this.guestName,
    required this.guestEmail,
    required this.guestPhone,
    required this.adults,
    required this.children,
    required this.nights,
    required this.deposit,
  });

  factory Reservation.fromJson(Map<String, dynamic> json) => Reservation(
        id: json['id'] as String,
        room: json['room'] as String,
        checkIn: json['checkIn'] as String,
        checkOut: json['checkOut'] as String,
        status: json['status'] as String,
        specialRequest: json['specialRequest'] as String?,
        version: ((json['version'] ?? const <String, dynamic>{}) as Map)
            .map((name, count) => MapEntry(name as String, count as int)),
        guestName: json['guestName'] as String? ?? '',
        guestEmail: json['guestEmail'] as String? ?? '',
        guestPhone: json['guestPhone'] as String?,
        adults: json['adults'] as int? ?? 1,
        children: json['children'] as int? ?? 0,
        nights: json['nights'] as int? ?? 0,
        deposit: json['deposit'] as num? ?? 0,
      );

  bool get isConfirmed => status == 'Confirmed';

  /// Bron holati mehmon nuqtai nazaridan: kelgusi, hozir yashayapti, yakunlangan, bekor, jarayonda.
  StayPhase phase(DateTime today) {
    if (status == 'Cancelled') return StayPhase.cancelled;
    if (status == 'Pending') return StayPhase.pending;
    final day = DateTime(today.year, today.month, today.day);
    final start = DateTime.parse(checkIn);
    final end = DateTime.parse(checkOut);
    if (!day.isBefore(end)) return StayPhase.completed;
    if (!day.isBefore(start)) return StayPhase.inStay;
    return StayPhase.upcoming;
  }
}

enum StayPhase { upcoming, inStay, completed, cancelled, pending }

List<String> _strings(Object? value) =>
    [for (final item in (value as List? ?? const [])) item as String];
