/// Bo'sh xonalar qidiruvi uchun cache (P08): Redis'da cache-aside, TTL va versiya bilan.
///
/// PostgreSQL — haqiqat manbai. Redis qidiruv javoblarining nusxalarini 30 soniya saqlaydi.
/// Bron qilish va bekor qilish cache'ni hech qachon o'qimaydi.
library;

import 'package:redis/redis.dart';

const ttlSeconds = 30;
const versionKey = 'availability:version';

/// Cache ishlatadigan uchta Redis buyrug'i: GET, TTL bilan SET va INCR.
abstract interface class KeyValueStore {
  Future<String?> get(String key);
  Future<void> set(String key, String value, int ttlSeconds);
  Future<void> increment(String key);
}

/// Uchta buyruq, Redis'ga yuboriladi.
class RedisKeyValueStore implements KeyValueStore {
  final Command _command;

  RedisKeyValueStore(this._command);

  @override
  Future<String?> get(String key) async {
    final value = await _command.send_object(['GET', key]);
    return value as String?;
  }

  @override
  Future<void> set(String key, String value, int ttlSeconds) async {
    await _command.send_object(['SET', key, value, 'EX', '$ttlSeconds']);
  }

  @override
  Future<void> increment(String key) async {
    await _command.send_object(['INCR', key]);
  }
}

/// Qidiruv javoblarining nusxalari: bitta turish uchun bo'sh xona raqamlari, masalan "R7,R8".
class AvailabilityCache {
  final KeyValueStore _store;

  AvailabilityCache(this._store);

  Future<String> key(String checkIn, String checkOut) async {
    // Versiya kalitning bir qismi: uni oshirish barcha eski nusxalarni yetib bo'lmas qiladi.
    final version = await _store.get(versionKey) ?? '0';
    return 'availability:v$version:$checkIn:$checkOut';
  }

  Future<String?> get(String key) => _store.get(key);

  Future<void> set(String key, String roomNumbers) =>
      _store.set(key, roomNumbers, ttlSeconds);

  /// Bron yoki bekor qilish nima bo'sh ekanini o'zgartirdi: har bir keshlangan qidiruv eskirdi.
  Future<void> invalidate() => _store.increment(versionKey);
}
