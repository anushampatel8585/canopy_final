import '../helpers/load_fonts.dart';
import 'package:canopy/models/habit.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/theme/app_theme.dart';
import 'package:canopy/widgets/past_date_log_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

Habit _habit({
  GoalType goal = GoalType.simpleCompletion,
  int createdDaysAgo = 30,
}) => Habit(
  id: 'h',
  name: 'Read',
  iconKey: 'x',
  colorValue: 0xFF3DDC97,
  fontFamilyKey: 'modernSans',
  goalType: goal,
  targetValue: goal == GoalType.simpleCompletion ? null : 8,
  targetUnit: goal == GoalType.simpleCompletion ? null : 'glasses',
  createdAt: addCalendarDays(_today(), -createdDaysAgo),
);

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

  Future<HabitRepository> openSheet(
    WidgetTester t,
    Habit habit,
    DateTime date,
  ) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final repo = (await t.runAsync(() async {
      final r = HabitRepository();
      await r.load();
      await r.replaceHabits([habit]);
      return r;
    }))!;
    await t.pumpWidget(
      ChangeNotifierProvider<HabitRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () =>
                    PastDateLogSheet.show(ctx, habit: habit, date: date),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    return repo;
  }

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await t.pumpAndSettle();
  }

  testWidgets('shows the formatted date, and "Today" prefix for today', (
    t,
  ) async {
    await openSheet(t, _habit(), _today());
    expect(find.textContaining('Today'), findsWidgets);
  });

  testWidgets('past date has no "Today" prefix', (t) async {
    final d = addCalendarDays(_today(), -3);
    await openSheet(t, _habit(), d);
    expect(find.textContaining('Today •'), findsNothing);
  });

  testWidgets(
    'simple habit: tapping the toggle logs that past day, again removes',
    (t) async {
      final day = addCalendarDays(_today(), -2);
      final repo = await openSheet(t, _habit(), day);
      expect(repo.habits.first.isCompletedOn(day), isFalse);
      await t.tap(find.text('Mark as completed'));
      await settle(t);
      expect(repo.habits.first.isCompletedOn(day), isTrue);
      await t.tap(find.text('Completed on this day'));
      await settle(t);
      expect(repo.habits.first.isCompletedOn(day), isFalse);
    },
  );

  testWidgets('count habit: + and − change progress, never below zero', (
    t,
  ) async {
    final day = addCalendarDays(_today(), -1);
    final repo = await openSheet(t, _habit(goal: GoalType.count), day);
    await t.tap(find.byIcon(Icons.remove_rounded));
    await settle(t);
    expect(repo.habits.first.progressFor(day), 0, reason: 'cannot go negative');
    await t.tap(find.byIcon(Icons.add_rounded));
    await settle(t);
    await t.tap(find.byIcon(Icons.add_rounded));
    await settle(t);
    expect(repo.habits.first.progressFor(day), 2);
    await t.tap(find.byIcon(Icons.remove_rounded));
    await settle(t);
    expect(repo.habits.first.progressFor(day), 1);
  });

  testWidgets(
    'count habit: reaching the target marks the day complete, never exceeds it',
    (t) async {
      final day = addCalendarDays(_today(), -1);
      final repo = await openSheet(t, _habit(goal: GoalType.count), day);
      for (var i = 0; i < 10; i++) {
        await t.tap(find.byIcon(Icons.add_rounded));
        await settle(t);
      }
      expect(
        repo.habits.first.progressFor(day),
        8,
        reason: 'clamped to target',
      );
      expect(repo.habits.first.isCompletedOn(day), isTrue);
    },
  );

  testWidgets('duration habit renders and logs in steps', (t) async {
    final day = addCalendarDays(_today(), -1);
    final repo = await openSheet(t, _habit(goal: GoalType.duration), day);
    await t.tap(find.byIcon(Icons.add_rounded));
    await settle(t);
    expect(repo.habits.first.progressFor(day), greaterThan(0));
  });

  testWidgets('Clear log removes a logged day; Done closes the sheet', (
    t,
  ) async {
    final day = addCalendarDays(_today(), -2);
    final repo = await openSheet(t, _habit(), day);
    await t.tap(find.text('Mark as completed'));
    await settle(t);
    expect(repo.habits.first.isCompletedOn(day), isTrue);
    await t.tap(find.text('Clear log'));
    await settle(t);
    expect(repo.habits.first.completionHistory, isEmpty);
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('a date before the habit existed cannot be logged', (t) async {
    final day = addCalendarDays(_today(), -10);
    final repo = await openSheet(t, _habit(createdDaysAgo: 3), day);
    await t.tap(find.text('Mark as completed'), warnIfMissed: false);
    await settle(t);
    expect(repo.habits.first.completionHistory, isEmpty);
  });
}
