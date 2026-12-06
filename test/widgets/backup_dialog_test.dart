import 'dart:convert';

import '../helpers/load_fonts.dart';
import 'package:canopy/models/habit.dart';
import 'package:canopy/services/backup_service.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/services/settings_service.dart';
import 'package:canopy/theme/app_theme.dart';
import 'package:canopy/widgets/backup_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Habit _habit(String id, {int history = 3}) {
  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  return Habit(
    id: id,
    name: 'Habit $id',
    iconKey: 'x',
    colorValue: 0xFF3DDC97,
    fontFamilyKey: 'modernSans',
    createdAt: addCalendarDays(today, -history - 1),
    completionHistory: [
      for (var d = 0; d < history; d++)
        CompletionEntry(
          date: addCalendarDays(today, -d),
          progressValue: 1,
          completed: true,
        ),
    ],
  );
}

late String clipboardText;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    clipboardText = '';
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final n in const [
      'flutter_timezone',
      'dexterous.com/flutter/local_notifications',
    ]) {
      m.setMockMethodCallHandler(MethodChannel(n), (_) async => null);
    }
    m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map)['text'] as String;
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': clipboardText};
      }
      return null;
    });
  });

  Future<HabitRepository> repoWith(WidgetTester t, List<Habit> habits) async {
    return (await t.runAsync(() async {
      final r = HabitRepository();
      await r.load();
      await r.replaceHabits(habits);
      return r;
    }))!;
  }

  Future<void> open(
    WidgetTester t,
    HabitRepository repo,
    void Function(BuildContext) show,
  ) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider<HabitRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => show(ctx),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
  }

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'Export: Copy JSON puts a valid, complete backup on the clipboard',
    (t) async {
      final repo = await repoWith(t, [_habit('a'), _habit('b', history: 5)]);
      await open(t, repo, BackupExportDialog.show);
      expect(find.text('Copy JSON'), findsOneWidget);
      await t.tap(find.text('Copy JSON'));
      await settle(t);

      expect(clipboardText, isNotEmpty);
      final decoded = jsonDecode(clipboardText) as Map<String, dynamic>;
      expect((decoded['habits'] as List).length, 2);
      expect(BackupService().validateBackupJson(clipboardText).isValid, isTrue);
      expect(find.text('Copy JSON'), findsNothing, reason: 'dialog closed');
    },
  );

  testWidgets('Export: Close just closes, clipboard untouched', (t) async {
    final repo = await repoWith(t, [_habit('a')]);
    await open(t, repo, BackupExportDialog.show);
    await t.tap(find.text('Close'));
    await t.pumpAndSettle();
    expect(clipboardText, isEmpty);
  });

  testWidgets('Restore: invalid JSON shows an error and cannot be restored', (
    t,
  ) async {
    final repo = await repoWith(t, [_habit('keep')]);
    await open(t, repo, BackupRestoreDialog.show);
    await t.enterText(find.byType(TextField), '{ not json');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    final button = t.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Preview & Restore'),
    );
    expect(button.onPressed, isNull);
    expect(repo.habits.map((h) => h.id), ['keep']);
  });

  testWidgets('Restore: valid backup needs two taps, then replaces all data', (
    t,
  ) async {
    final source = await repoWith(t, [_habit('x1'), _habit('x2', history: 7)]);
    final json = BackupService().createBackupJson(
      habits: source.habits,
      settings: SettingsService(),
    );
    final target = await repoWith(t, [_habit('old')]);
    await open(t, target, BackupRestoreDialog.show);
    await t.enterText(find.byType(TextField), json);
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();

    await t.tap(find.text('Preview & Restore'));
    await t.pumpAndSettle();
    expect(find.text('Confirm Overwrite'), findsOneWidget);
    expect(target.habits.map((h) => h.id), [
      'old',
    ], reason: 'first tap must not change data');

    await t.tap(find.text('Confirm Overwrite'));
    await settle(t);
    expect(target.habits.map((h) => h.id).toSet(), {'x1', 'x2'});
    expect(
      target.habits.firstWhere((h) => h.id == 'x2').completionHistory.length,
      7,
    );
  });

  testWidgets('Restore: Paste from clipboard fills and validates', (t) async {
    final source = await repoWith(t, [_habit('p1')]);
    clipboardText = BackupService().createBackupJson(
      habits: source.habits,
      settings: SettingsService(),
    );
    final target = await repoWith(t, []);
    await open(t, target, BackupRestoreDialog.show);
    await t.tap(find.text('Paste from Clipboard'));
    await settle(t);
    final button = t.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Preview & Restore'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets(
    'Restore: editing the text after the preview cancels confirmation',
    (t) async {
      final source = await repoWith(t, [_habit('e1')]);
      final json = BackupService().createBackupJson(
        habits: source.habits,
        settings: SettingsService(),
      );
      final target = await repoWith(t, []);
      await open(t, target, BackupRestoreDialog.show);
      await t.enterText(find.byType(TextField), json);
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      await t.tap(find.text('Preview & Restore'));
      await t.pumpAndSettle();
      expect(find.text('Confirm Overwrite'), findsOneWidget);
      await t.enterText(find.byType(TextField), '$json ');
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      expect(find.text('Confirm Overwrite'), findsNothing);
    },
  );

  testWidgets('Reset: Cancel keeps data; Delete All Habits clears it', (
    t,
  ) async {
    final repo = await repoWith(t, [_habit('a'), _habit('b')]);
    await open(t, repo, BackupResetDialog.show);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(repo.habits.length, 2);

    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete All Habits'));
    await settle(t);
    expect(repo.habits, isEmpty);
  });
}
