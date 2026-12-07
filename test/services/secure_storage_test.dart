import 'dart:convert';
import 'dart:typed_data';

import 'package:canopy/models/habit.dart';
import 'package:canopy/services/backup_file_service.dart';
import 'package:canopy/services/habit_storage_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> habit(String id) => {
  'id': id,
  'name': 'Habit $id',
  'iconKey': 'star',
  'colorValue': 0xFF5FD8C9,
  'fontFamilyKey': 'modernSans',
  'createdAt': '2026-01-01T00:00:00.000',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('encrypted habit storage', () {
    test('saves into secure storage, not plain preferences', () async {
      final svc = HabitStorageService();
      await svc.saveHabits(await _habits(['a', 'b']));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('canopy_habits_v1'), isNull);
      expect(
        await const FlutterSecureStorage().read(key: 'canopy_habits_v1'),
        contains('Habit a'),
      );
      expect((await svc.loadHabits()).map((h) => h.id), ['a', 'b']);
      expect(await svc.hasStoredHabits(), isTrue);
    });

    test('migrates old plain-text data, then removes the plain copy', () async {
      SharedPreferences.setMockInitialValues({
        'canopy_habits_v1': jsonEncode([habit('old1'), habit('old2')]),
      });
      final svc = HabitStorageService();
      final loaded = await svc.loadHabits();
      expect(loaded.map((h) => h.id), ['old1', 'old2']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('canopy_habits_v1'), isFalse);
      expect(
        await const FlutterSecureStorage().read(key: 'canopy_habits_v1'),
        isNotNull,
      );
      // second load comes from encrypted storage
      expect((await svc.loadHabits()).length, 2);
    });

    test('clearAll keeps an explicit empty list', () async {
      final svc = HabitStorageService();
      await svc.saveHabits(await _habits(['a']));
      await svc.clearAll();
      expect(await svc.hasStoredHabits(), isTrue);
      expect(await svc.loadHabits(), isEmpty);
    });

    test('unreadable data is kept, not deleted', () async {
      await const FlutterSecureStorage().write(
        key: 'canopy_habits_v1',
        value: 'not json',
      );
      final svc = HabitStorageService();
      expect(await svc.loadHabits(), isEmpty);
      expect(
        await const FlutterSecureStorage().read(
          key: 'canopy_habits_v1_unreadable',
        ),
        'not json',
      );
    });

    test('falls back to plain preferences if secure storage fails', () async {
      final svc = HabitStorageService(secureStorage: _BrokenStorage());
      await svc.saveHabits(await _habits(['x']));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('canopy_habits_v1'), contains('Habit x'));
      expect((await svc.loadHabits()).single.id, 'x');
    });

    test('unreadable encrypted habits are never overwritten', () async {
      SharedPreferences.setMockInitialValues({
        'canopy_habits_encrypted_v1': true,
      });
      final svc = HabitStorageService(secureStorage: _BrokenStorage());
      expect(await svc.hasStoredHabits(), isTrue); // no sample seeding
      await expectLater(svc.loadHabits(), throwsException);
      await expectLater(svc.saveHabits([]), throwsStateError);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('canopy_habits_v1'), isFalse);

      // an explicit restore by the user still works
      await svc.saveHabits([], overwrite: true);
      expect(await svc.loadHabits(), isEmpty);
    });

    test('a newer plain copy wins over an older encrypted one', () async {
      FlutterSecureStorage.setMockInitialValues({
        'canopy_habits_v1': jsonEncode([habit('stale')]),
      });
      SharedPreferences.setMockInitialValues({
        'canopy_habits_v1': jsonEncode([habit('newer')]),
      });
      final svc = HabitStorageService();
      expect((await svc.loadHabits()).single.id, 'newer');
      expect((await svc.loadHabits()).single.id, 'newer');
    });
  });

  group('backup files', () {
    final originalSharer = BackupFileService.sharer;
    final originalPicker = BackupFileService.picker;
    tearDown(() {
      BackupFileService.sharer = originalSharer;
      BackupFileService.picker = originalPicker;
    });

    test('file name has the date', () {
      expect(
        BackupFileService.fileNameFor(DateTime(2026, 3, 9)),
        'canopy-backup-2026-03-09.json',
      );
    });

    test('shareBackup passes the JSON bytes and name to the sharer', () async {
      Uint8List? got;
      String? name;
      BackupFileService.sharer = (b, n) async {
        got = b;
        name = n;
      };
      await BackupFileService.shareBackup('{"a":1}', now: DateTime(2026, 1, 2));
      expect(utf8.decode(got!), '{"a":1}');
      expect(name, 'canopy-backup-2026-01-02.json');
    });

    test('pickBackupText returns text, null on cancel, rejects huge', () async {
      BackupFileService.picker = () async =>
          Uint8List.fromList(utf8.encode('hi'));
      expect(await BackupFileService.pickBackupText(), 'hi');
      BackupFileService.picker = () async => null;
      expect(await BackupFileService.pickBackupText(), isNull);
      BackupFileService.picker = () async => Uint8List(20 * 1000 * 1000 + 1);
      expect(BackupFileService.pickBackupText(), throwsFormatException);
    });
  });
}

Future<List<Habit>> _habits(List<String> ids) async {
  // build real Habit objects through fromJson
  final s = HabitStorageService();
  SharedPreferences.setMockInitialValues({
    'canopy_habits_v1': jsonEncode([for (final i in ids) habit(i)]),
  });
  final list = await s.loadHabits();
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  return list;
}

class _BrokenStorage implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw Exception('keystore unavailable');
}
