import '../helpers/load_fonts.dart';
import 'package:canopy/models/habit.dart';
import 'package:canopy/screens/main_navigation.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Habit _habit(String id, GoalType goal, int history) {
  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  return Habit(
    id: id,
    name: 'Habit $id',
    iconKey: 'x',
    colorValue: 0xFF3DDC97,
    fontFamilyKey: 'modernSans',
    goalType: goal,
    targetValue: goal == GoalType.simpleCompletion ? null : 8,
    targetUnit: goal == GoalType.simpleCompletion ? null : 'glasses',
    createdAt: addCalendarDays(today, -history - 1),
    completionHistory: [
      for (var d = 0; d < history; d++)
        CompletionEntry(
          date: addCalendarDays(today, -d),
          progressValue: goal == GoalType.simpleCompletion ? 1 : 8,
          completed: true,
        ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final n in const [
      'flutter_timezone',
      'dexterous.com/flutter/local_notifications',
    ]) {
      m.setMockMethodCallHandler(MethodChannel(n), (_) async => null);
    }
  });

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('360x640 phone, text scale $scale: every tab lays out', (
      t,
    ) async {
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);

      final repo = (await t.runAsync(() async {
        final r = HabitRepository();
        await r.load();
        await r.replaceHabits([
          _habit('1', GoalType.simpleCompletion, 10),
          _habit('2', GoalType.count, 10),
          _habit('3', GoalType.duration, 3),
        ]);
        return r;
      }))!;

      final problems = <String>[];
      final previous = FlutterError.onError;
      String where = 'startup';
      FlutterError.onError = (d) {
        final text = d.toString().replaceAll('\\', '/');
        final spots = RegExp(
          r'lib/[\w/]+\.dart:\d+',
        ).allMatches(text).map((m) => m.group(0)).toSet();
        final first = d.exception.toString().split('\n').first;
        problems.add('$where: $first $spots');
      };
      addTearDown(() => FlutterError.onError = previous);

      await t.pumpWidget(
        ChangeNotifierProvider<HabitRepository>.value(
          value: repo,
          child: MaterialApp(
            theme: AppTheme.dark,
            builder: (c, w) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: w!,
            ),
            home: const MainNavigation(),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final label in ['Home', 'Stats', 'Streaks', 'Settings']) {
        where = label;
        await t.tap(find.text(label).last);
        await t.pumpAndSettle();
      }
      FlutterError.onError = previous;
      expect(problems.toSet().toList(), isEmpty, reason: 'scale $scale');
    });
  }
}
