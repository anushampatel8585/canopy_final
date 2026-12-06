import 'dart:convert';

import 'package:canopy/services/backup_service.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/services/habit_storage_service.dart';
import 'package:canopy/services/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> habitJson(
  String id, [
  Map<String, dynamic> extra = const {},
]) => {
  'id': id,
  'name': 'Habit $id',
  'iconKey': 'star',
  'colorValue': 0xFF5FD8C9,
  'fontFamilyKey': 'modernSans',
  'createdAt': '2026-01-01T00:00:00.000',
  ...extra,
};

String backup(
  List<Map<String, dynamic>> habits, {
  Map<String, dynamic>? settings,
}) => jsonEncode({
  'schemaVersion': 1,
  'exportedAt': '2026-01-01T00:00:00Z',
  'settings': settings ?? {},
  'habits': habits,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('backup validation', () {
    final svc = BackupService();

    test('rejects duplicate habit ids', () {
      final r = svc.validateBackupJson(
        backup([habitJson('a'), habitJson('a')]),
      );
      expect(r.isValid, isFalse);
      expect(r.error, contains('repeats an id'));
    });

    test('rejects more habits than the limit', () {
      final many = [
        for (var i = 0; i < BackupService.maxHabits + 1; i++) habitJson('h$i'),
      ];
      final r = svc.validateBackupJson(backup(many));
      expect(r.isValid, isFalse);
      expect(r.error, contains('too many habits'));
    });

    test('rejects oversized input before parsing it', () {
      final r = svc.validateBackupJson(
        'a' * (BackupService.maxBackupCharacters + 1),
      );
      expect(r.isValid, isFalse);
      expect(r.error, contains('too large'));
    });

    test('a backup with a malformed day list restores to a safe habit', () {
      final r = svc.validateBackupJson(
        backup([
          habitJson('a', {
            'selectedDays': ['x', 4],
            'fontWeightIndex': 99,
          }),
        ]),
      );
      expect(r.isValid, isTrue);
      final h = r.parsedHabits!.single;
      expect(h.selectedDays, [4]);
      expect(h.fontWeightIndex, 3);
      expect(() => jsonEncode(h.toJson()), returnsNormally);
    });
  });

  group('settings', () {
    test('restore ignores a malformed evening check-in time', () async {
      final settings = SettingsService();
      await settings.init();
      await settings.setEveningCheckinTime('20:30');
      await settings.restoreFromJson({'eveningCheckinTime': '99:99'});
      expect(settings.eveningCheckinTime, '20:30');
      await settings.restoreFromJson({'eveningCheckinTime': '07:05'});
      expect(settings.eveningCheckinTime, '07:05');
    });

    test('user name is limited and listeners are notified', () async {
      final settings = SettingsService();
      var notifications = 0;
      void listener() => notifications++;
      settings.addListener(listener);
      await settings.setUserName('n' * 500);
      settings.removeListener(listener);
      expect(settings.userName.length, SettingsService.maxUserNameLength);
      expect(notifications, greaterThan(0));
    });
  });

  group('storage resilience', () {
    test(
      'invalid JSON yields no habits and keeps a copy of the raw text',
      () async {
        SharedPreferences.setMockInitialValues({
          'canopy_habits_v1': '{not json',
        });
        expect(await HabitStorageService().loadHabits(), isEmpty);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('canopy_habits_v1_unreadable'), '{not json');
      },
    );

    test('one damaged habit does not hide the others', () async {
      SharedPreferences.setMockInitialValues({
        'canopy_habits_v1': jsonEncode([
          habitJson('good'),
          {'id': 'bad'}, // missing required fields
          habitJson('good'), // duplicate id
          habitJson('also-good'),
        ]),
      });
      final habits = await HabitStorageService().loadHabits();
      expect(habits.map((h) => h.id), ['good', 'also-good']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('canopy_habits_v1_unreadable'), isNotNull);
    });

    test('clean data is not flagged as unreadable', () async {
      SharedPreferences.setMockInitialValues({
        'canopy_habits_v1': jsonEncode([habitJson('a')]),
      });
      expect(await HabitStorageService().loadHabits(), hasLength(1));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('canopy_habits_v1_unreadable'), isFalse);
    });
  });

  group('HabitRepository.load', () {
    test(
      'finishes loading (no endless spinner) when stored data is corrupt',
      () async {
        SharedPreferences.setMockInitialValues({
          'canopy_habits_v1': '{not json',
        });
        final repo = HabitRepository();
        await repo.load();
        expect(repo.isLoading, isFalse);
        expect(repo.habits, isEmpty);
      },
    );

    test(
      'first launch seeds sample habits whose history starts at creation',
      () async {
        final repo = HabitRepository();
        await repo.load();
        expect(repo.isLoading, isFalse);
        expect(repo.habits, isNotEmpty);
        for (final h in repo.habits) {
          for (final e in h.completionHistory) {
            expect(
              h.isBeforeCreation(e.date),
              isFalse,
              reason: '${h.name} has history before its creation date',
            );
          }
        }
      },
    );
  });
}
