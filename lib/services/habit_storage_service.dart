import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/habit.dart';

/// Saves and loads habits from local device storage.
///
/// Habit data is encrypted at rest: it is stored in [FlutterSecureStorage]
/// (AES-GCM, with the key protected by the Android Keystore). Data written by
/// older versions in plain SharedPreferences is migrated on first load, then
/// the plain copy is removed. If secure storage cannot be written the service
/// falls back to SharedPreferences. If encrypted data exists but cannot be
/// read, it is left untouched and ordinary saves are refused.
///
/// loadHabits()/saveHabits() are the ONLY seam the rest of the app talks to.
class HabitStorageService {
  HabitStorageService({FlutterSecureStorage? secureStorage})
    : _secure =
          secureStorage ??
          // The plugin's default erases everything when a read fails.
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
          );

  final FlutterSecureStorage _secure;

  static const _habitsKey = 'canopy_habits_v1';

  /// Unreadable stored data is copied here (never deleted) so a parsing
  /// problem can never silently destroy the user's history.
  static const _corruptKey = 'canopy_habits_v1_unreadable';

  /// Plain flag recording that habits exist in encrypted storage.
  static const _encryptedFlag = 'canopy_habits_encrypted_v1';

  bool _readFailed = false;

  Future<bool> _secureWrite(String key, String value) async {
    try {
      await _secure.write(key: key, value: value);
      return await _secure.read(key: key) == value;
    } catch (e) {
      debugPrint('Secure storage write failed: $e');
      return false;
    }
  }

  Future<bool> hasStoredHabits() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_habitsKey) || prefs.containsKey(_encryptedFlag)) {
      return true;
    }
    try {
      return await _secure.read(key: _habitsKey) != null;
    } catch (e) {
      debugPrint('Secure storage read failed: $e');
      return false;
    }
  }

  /// Returns the stored text, migrating plain-text data when found. A plain
  /// copy is always the newest one, because every successful encrypted write
  /// removes it. Throws if encrypted habits exist but cannot be read.
  Future<String?> _readRaw() async {
    final prefs = await SharedPreferences.getInstance();
    final plain = prefs.getString(_habitsKey);
    if (plain == null) {
      try {
        return await _secure.read(key: _habitsKey);
      } catch (e) {
        debugPrint('Secure storage read failed: $e');
        if (prefs.containsKey(_encryptedFlag)) rethrow;
        return null;
      }
    }

    // The plain copy is removed only after the encrypted copy reads back
    // identically (no data is ever lost).
    await _writeRaw(plain);
    final oldCorrupt = prefs.getString(_corruptKey);
    if (oldCorrupt != null && await _secureWrite(_corruptKey, oldCorrupt)) {
      await prefs.remove(_corruptKey);
    }
    return plain;
  }

  Future<void> _writeRaw(String value) async {
    final prefs = await SharedPreferences.getInstance();
    if (await _secureWrite(_habitsKey, value)) {
      await prefs.setBool(_encryptedFlag, true);
      await prefs.remove(_habitsKey);
      return;
    }
    await prefs.setString(_habitsKey, value);
  }

  Future<void> _keepUnreadableCopy(String raw) async {
    if (await _secureWrite(_corruptKey, raw)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_corruptKey, raw);
  }

  /// Loads every readable habit. A damaged habit is skipped instead of
  /// making all habits unreadable; the original text is preserved.
  Future<List<Habit>> loadHabits() async {
    final String? raw;
    try {
      raw = await _readRaw();
    } catch (_) {
      _readFailed = true;
      rethrow;
    }
    _readFailed = false;
    if (raw == null || raw.isEmpty) return [];

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      debugPrint('Stored habits are not valid JSON: $e');
      await _keepUnreadableCopy(raw);
      return [];
    }

    if (decoded is! List) {
      await _keepUnreadableCopy(raw);
      return [];
    }

    final habits = <Habit>[];
    final seenIds = <String>{};
    var skipped = 0;
    for (final item in decoded) {
      try {
        if (item is! Map) {
          throw const FormatException('Habit is not an object.');
        }
        final habit = Habit.fromJson(Map<String, dynamic>.from(item));
        if (!seenIds.add(habit.id)) {
          throw FormatException('Duplicate habit id ${habit.id}.');
        }
        habits.add(habit);
      } on FormatException catch (e) {
        skipped++;
        debugPrint('Skipping unreadable habit: $e');
      }
    }

    if (skipped > 0) {
      await _keepUnreadableCopy(raw);
    }
    return habits;
  }

  /// [overwrite] is for an explicit restore or reset by the user. Without it,
  /// nothing is written over habits that could not be read.
  Future<void> saveHabits(List<Habit> habits, {bool overwrite = false}) async {
    if (_readFailed && !overwrite) {
      throw StateError('Stored habits could not be read; not overwriting.');
    }
    final encoded = jsonEncode(habits.map((h) => h.toJson()).toList());
    await _writeRaw(encoded);
    _readFailed = false;
  }

  Future<void> clearAll() async {
    // Keep an explicit empty list so first-launch sample habits are not
    // recreated after the user intentionally resets or deletes all habits.
    await _writeRaw('[]');
  }
}
