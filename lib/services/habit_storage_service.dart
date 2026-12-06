import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/habit.dart';

/// Saves and loads habits from local device storage.
///
/// This is intentionally simple (SharedPreferences + JSON) for the first
/// functional version. loadHabits()/saveHabits() are the ONLY seam the
/// rest of the app talks to — swapping this for Cloud Firestore later
/// means rewriting just this file.
class HabitStorageService {
  static const _habitsKey = 'canopy_habits_v1';

  /// Unreadable stored data is copied here (never deleted) so a parsing
  /// problem can never silently destroy the user's history.
  static const _corruptKey = 'canopy_habits_v1_unreadable';

  Future<bool> hasStoredHabits() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_habitsKey);
  }

  /// Loads every readable habit. A damaged habit is skipped instead of
  /// making all habits unreadable; the original text is preserved.
  Future<List<Habit>> loadHabits() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_habitsKey);
    if (raw == null || raw.isEmpty) return [];

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      debugPrint('Stored habits are not valid JSON: $e');
      await prefs.setString(_corruptKey, raw);
      return [];
    }

    if (decoded is! List) {
      await prefs.setString(_corruptKey, raw);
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
      await prefs.setString(_corruptKey, raw);
    }
    return habits;
  }

  Future<void> saveHabits(List<Habit> habits) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(habits.map((h) => h.toJson()).toList());
    await prefs.setString(_habitsKey, encoded);
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    // Keep an explicit empty list so first-launch sample habits are not
    // recreated after the user intentionally resets or deletes all habits.
    await prefs.setString(_habitsKey, '[]');
  }
}
