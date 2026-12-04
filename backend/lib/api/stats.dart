import 'dart:async';

import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/rooms.dart';

/// GET /stats ning to'rtta hisoblagichi. Dart bitta isolate'da ishlaydi, shuning uchun `+= 1` aniq.
class Stats {
  final Map<String, int> _counts = {
    'searches': 0,
    'databaseQueries': 0,
    'cacheHits': 0,
    'cacheMisses': 0,
  };

  void add(String name) => _counts[name] = _counts[name]! + 1;

  Map<String, int> asMap() => Map.of(_counts);
}

/// Har bir chaqiruvni haqiqiy store'ga uzatadi va sanaydi: har bir chaqiruv bazaga bitta savol.
class CountingReservationStore implements ReservationStore {
  final ReservationStore _store;
  final Stats _stats;

  CountingReservationStore(this._store, this._stats);

  @override
  FutureOr<int> count() {
    _stats.add('databaseQueries');
    return _store.count();
  }

  @override
  FutureOr<bool> hasOverlap(Room room, DateRange stay) {
    _stats.add('databaseQueries');
    return _store.hasOverlap(room, stay);
  }

  @override
  FutureOr<String> nextReservationId() {
    _stats.add('databaseQueries');
    return _store.nextReservationId();
  }

  @override
  FutureOr<void> save(Reservation reservation) {
    _stats.add('databaseQueries');
    return _store.save(reservation);
  }

  @override
  FutureOr<Reservation?> find(String id) {
    _stats.add('databaseQueries');
    return _store.find(id);
  }

  @override
  FutureOr<int> countConfirmed(Room room, DateRange stay) {
    _stats.add('databaseQueries');
    return _store.countConfirmed(room, stay);
  }

  @override
  FutureOr<List<Reservation>> findByEmail(String email) {
    _stats.add('databaseQueries');
    return _store.findByEmail(email);
  }

  @override
  FutureOr<SpecialRequestState?> lockSpecialRequest(String id) {
    _stats.add('databaseQueries');
    return _store.lockSpecialRequest(id);
  }

  @override
  FutureOr<void> writeSpecialRequest(
      String id, String? text, Map<String, int> version) {
    _stats.add('databaseQueries');
    return _store.writeSpecialRequest(id, text, version);
  }

  @override
  FutureOr<void> keepClash(String id, SpecialRequestState kept,
      String? otherText, Map<String, int> otherVersion) {
    _stats.add('databaseQueries');
    return _store.keepClash(id, kept, otherText, otherVersion);
  }
}
