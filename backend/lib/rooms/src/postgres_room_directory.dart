import 'dart:convert';

import 'package:hotel_booking/rooms/rooms.dart';
import 'package:postgres/postgres.dart';

/// hotels, rooms va restaurants jadvallaridan katalogni o'qiydi. Massivlar va jsonb matn sifatida
/// olinadi, shunda drayverning maxsus turlariga bog'liq bo'lmaymiz.
class PostgresRoomDirectory implements RoomDirectory {
  final Session _session;

  PostgresRoomDirectory(this._session);

  static List<String> _list(Object? json) =>
      [for (final item in jsonDecode(json as String) as List) item as String];

  static Map<String, String> _texts(Object? json) =>
      (jsonDecode(json as String) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String));

  @override
  Future<List<HotelInfo>> hotels() async {
    final roomRows = await _session.execute(
        'SELECT number, type, hotel_id, CAST(price_per_night AS text), capacity, beds, size_m2, '
        'CAST(array_to_json(amenities) AS text), CAST(array_to_json(images) AS text) '
        'FROM rooms WHERE in_service ORDER BY price_per_night, number');
    final rooms = <String, List<RoomDetails>>{};
    for (final row in roomRows) {
      final details = RoomDetails(
        number: row[0] as String,
        type: row[1] as String,
        hotelId: row[2] as String,
        pricePerNight: num.parse(row[3] as String),
        capacity: row[4] as int,
        beds: row[5] as String,
        sizeM2: row[6] as int,
        amenities: _list(row[7]),
        images: _list(row[8]),
      );
      rooms.putIfAbsent(details.hotelId, () => []).add(details);
    }
    final hotelRows = await _session.execute(
        'SELECT id, name, region, city, category, address, stars, CAST(rating AS text), reviews, '
        'CAST(description AS text), CAST(array_to_json(amenities) AS text), '
        'CAST(array_to_json(images) AS text), latitude, longitude, check_in_time, check_out_time '
        'FROM hotels ORDER BY rating DESC, name');
    return [
      for (final row in hotelRows)
        HotelInfo(
          id: row[0] as String,
          name: row[1] as String,
          region: row[2] as String,
          city: row[3] as String,
          category: row[4] as String,
          address: row[5] as String,
          stars: row[6] as int,
          rating: num.parse(row[7] as String),
          reviews: row[8] as int,
          description: _texts(row[9]),
          amenities: _list(row[10]),
          images: _list(row[11]),
          latitude: row[12] as double,
          longitude: row[13] as double,
          checkInTime: row[14] as String,
          checkOutTime: row[15] as String,
          rooms: rooms[row[0] as String] ?? const [],
        ),
    ];
  }

  @override
  Future<List<RestaurantInfo>> restaurants() async {
    final rows = await _session.execute(
        'SELECT id, name, region, city, cuisine, price_level, CAST(rating AS text), reviews, hotel_id, '
        'address, opening_hours, image, latitude, longitude FROM restaurants ORDER BY rating DESC, name');
    return [
      for (final row in rows)
        RestaurantInfo(
          id: row[0] as String,
          name: row[1] as String,
          region: row[2] as String,
          city: row[3] as String,
          cuisine: row[4] as String,
          priceLevel: row[5] as int,
          rating: num.parse(row[6] as String),
          reviews: row[7] as int,
          hotelId: row[8] as String?,
          address: row[9] as String,
          openingHours: row[10] as String,
          image: row[11] as String,
          latitude: row[12] as double,
          longitude: row[13] as double,
        ),
    ];
  }
}
