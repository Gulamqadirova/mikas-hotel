import 'dart:async';

/// Xonaning sotuv uchun tavsifi: narx (EUR), sig'im, karavot, qulayliklar, rasmlar.
/// `Room` (raqam va tur) bron qoidasi uchun yetarli; bu sinf esa mehmonga ko'rsatiladigan katalog.
/// Matnlar kalit sifatida saqlanadi (`type`, `beds`, `amenities`): ilova ularni tanlangan tilga o'giradi.
class RoomDetails {
  final String number;
  final String type;
  final String hotelId;
  final num pricePerNight;
  final int capacity;
  final String beds;
  final int sizeM2;
  final List<String> amenities;
  final List<String> images;

  const RoomDetails({
    required this.number,
    required this.type,
    required this.hotelId,
    required this.pricePerNight,
    required this.capacity,
    required this.beds,
    required this.sizeM2,
    this.amenities = const [],
    this.images = const [],
  });

  Map<String, Object?> toJson() => {
        'number': number,
        'type': type,
        'hotelId': hotelId,
        'pricePerNight': pricePerNight,
        'capacity': capacity,
        'beds': beds,
        'sizeM2': sizeM2,
        'amenities': amenities,
        'images': images,
      };
}

/// Mehmonxona: viloyat, shahar, turi (shahar, tarixiy, tog'-chang'i, plyaj, tabiat), joylashuvi va xonalari.
class HotelInfo {
  final String id;
  final String name;
  final String region;
  final String city;
  final String category;
  final String address;
  final int stars;
  final num rating;
  final int reviews;

  /// Tavsif har tilda: {"uz": ..., "en": ..., "ru": ..., "ko": ...}.
  final Map<String, String> description;
  final List<String> amenities;
  final List<String> images;
  final double latitude;
  final double longitude;
  final String checkInTime;
  final String checkOutTime;
  final List<RoomDetails> rooms;

  const HotelInfo({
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
    required this.latitude,
    required this.longitude,
    this.amenities = const [],
    this.images = const [],
    this.checkInTime = '14:00',
    this.checkOutTime = '12:00',
    this.rooms = const [],
  });

  /// Eng arzon xona narxi ("... dan boshlab").
  num? get priceFrom => rooms.isEmpty
      ? null
      : rooms.map((room) => room.pricePerNight).reduce((a, b) => a < b ? a : b);

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'region': region,
        'city': city,
        'category': category,
        'address': address,
        'stars': stars,
        'rating': rating,
        'reviews': reviews,
        'description': description,
        'amenities': amenities,
        'images': images,
        'latitude': latitude,
        'longitude': longitude,
        'checkInTime': checkInTime,
        'checkOutTime': checkOutTime,
        'priceFrom': priceFrom,
        'rooms': [for (final room in rooms) room.toJson()],
      };
}

/// Restoran: mehmonxona ichida yoki yonida, oshxona turi va narx darajasi bilan.
class RestaurantInfo {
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

  const RestaurantInfo({
    required this.id,
    required this.name,
    required this.region,
    required this.city,
    required this.cuisine,
    required this.priceLevel,
    required this.rating,
    required this.reviews,
    required this.address,
    required this.openingHours,
    required this.image,
    required this.latitude,
    required this.longitude,
    this.hotelId,
  });

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'region': region,
        'city': city,
        'cuisine': cuisine,
        'priceLevel': priceLevel,
        'rating': rating,
        'reviews': reviews,
        'hotelId': hotelId,
        'address': address,
        'openingHours': openingHours,
        'image': image,
        'latitude': latitude,
        'longitude': longitude,
      };
}

/// Rooms ning ochiq kontrakti: mehmonxonalar, xonalar va restoranlar katalogi.
abstract interface class RoomDirectory {
  FutureOr<List<HotelInfo>> hotels();
  FutureOr<List<RestaurantInfo>> restaurants();
}

/// Ro'yxatdagi katalog: testlar va `--demo` uchun.
class InMemoryRoomDirectory implements RoomDirectory {
  final List<HotelInfo> _hotels;
  final List<RestaurantInfo> _restaurants;

  InMemoryRoomDirectory(List<HotelInfo> hotels, [List<RestaurantInfo> restaurants = const []])
      : _hotels = List.of(hotels),
        _restaurants = List.of(restaurants);

  @override
  List<HotelInfo> hotels() => List.of(_hotels);

  @override
  List<RestaurantInfo> restaurants() => List.of(_restaurants);
}
