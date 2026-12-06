import 'package:flutter/services.dart';
import '../helpers/load_fonts.dart';
import 'package:canopy/models/habit.dart';
import 'package:canopy/screens/home_screen.dart';
import 'package:canopy/screens/main_navigation.dart';
import 'package:canopy/screens/stats_screen.dart';
import 'package:canopy/screens/streaks_screen.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/services/settings_service.dart';
import 'package:canopy/theme/app_theme.dart';
import 'package:canopy/widgets/habit_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Habit habit(
  String id, {
  int history = 0,
  GoalType goal = GoalType.simpleCompletion,
}) {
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

Future<HabitRepository> repoWith(WidgetTester t, List<Habit> habits) async {
  SharedPreferences.setMockInitialValues({});
  // Built and driven outside fake time: its notification chain does real async work.
  return (await t.runAsync(() async {
    final repo = HabitRepository();
    await repo.load();
    await repo.replaceHabits(habits);
    return repo;
  }))!;
}

Widget host(HabitRepository repo, Widget child) =>
    ChangeNotifierProvider<HabitRepository>.value(
      value: repo,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: child),
      ),
    );

void useTallScreen(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // No native side exists in tests: answer plugin calls instead of hanging.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const [
      'flutter_timezone',
      'dexterous.com/flutter/local_notifications',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
        if (call.method == 'getLocalTimezone') return 'Asia/Calcutta';
        return null;
      });
    }
  });

  testWidgets('HabitCard: toggle/increment/decrement/tap fire callbacks', (
    t,
  ) async {
    useTallScreen(t);
    var toggles = 0, incs = 0, decs = 0, taps = 0;
    Future<void> show(Habit h) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HabitCard(
            habit: h,
            onIncrement: () => incs++,
            onDecrement: () => decs++,
            onToggleComplete: () => toggles++,
            onTap: () => taps++,
          ),
        ),
      ),
    );
    await show(habit('a'));
    await t.tap(find.byType(HabitCard));
    expect(taps, 1);
    await t.tap(find.byIcon(Icons.circle_outlined).hitTestable());
    expect(toggles, 1);

    await show(habit('b', goal: GoalType.count));
    await t.tap(find.byIcon(Icons.add_rounded).hitTestable());
    await t.tap(find.byIcon(Icons.remove_rounded).hitTestable());
    expect(incs, 1);
    expect(decs, 1);
  });

  testWidgets('Home: empty state when there are no habits', (t) async {
    useTallScreen(t);
    final repo = await repoWith(t, []);
    await t.pumpWidget(host(repo, const HomeScreen()));
    await t.pumpAndSettle();
    expect(find.byType(HabitCard), findsNothing);
    expect(noErrors(t), isTrue);
  });

  testWidgets('Home: lists habits and tapping a card toggles today', (t) async {
    useTallScreen(t);
    final repo = await repoWith(t, [
      habit('1'),
      habit('2', goal: GoalType.count),
    ]);
    await t.pumpWidget(host(repo, const HomeScreen()));
    await t.pumpAndSettle();
    expect(find.byType(HabitCard), findsNWidgets(2));
    expect(repo.habits.first.isCompletedToday, isFalse);
    Future<void> settle() async {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pumpAndSettle();
    }

    await t.tap(find.byIcon(Icons.circle_outlined).hitTestable().first);
    await settle();
    expect(repo.habits.first.isCompletedToday, isTrue);
    // tapping again un-completes it
    await t.tap(find.byIcon(Icons.check_rounded).hitTestable().first);
    await settle();
    expect(repo.habits.first.isCompletedToday, isFalse);
    expect(noErrors(t), isTrue);
  });

  testWidgets(
    'Stats and Streaks render with no habits, few habits and 3 years of data',
    (t) async {
      useTallScreen(t);
      for (final habits in [
        <Habit>[],
        [habit('1', history: 5)],
        [for (var i = 0; i < 6; i++) habit('$i', history: 1095)],
      ]) {
        final repo = await repoWith(t, habits);
        await t.pumpWidget(host(repo, const StatsScreen()));
        await t.pumpAndSettle();
        expect(noErrors(t), isTrue, reason: 'stats ${habits.length}');
        await t.pumpWidget(host(repo, const StreaksScreen()));
        await t.pumpAndSettle();
        expect(noErrors(t), isTrue, reason: 'streaks ${habits.length}');
      }
    },
  );

  testWidgets('Main navigation switches between all four tabs', (t) async {
    useTallScreen(t);
    final settings = SettingsService();
    await settings.init();
    final repo = await repoWith(t, [habit('1', history: 3)]);
    await t.pumpWidget(host(repo, const MainNavigation()));
    await t.pumpAndSettle();
    for (final label in ['Stats', 'Streaks', 'Settings', 'Home']) {
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
      expect(noErrors(t), isTrue, reason: label);
    }
  });

  testWidgets('Large font scale (2x) does not throw layout errors on Home', (
    t,
  ) async {
    useTallScreen(t);
    final repo = await repoWith(t, [
      habit('1', history: 4),
      habit('2', goal: GoalType.count),
    ]);
    await t.pumpWidget(
      ChangeNotifierProvider<HabitRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.dark,
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: w!,
          ),
          home: const Scaffold(body: HomeScreen()),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(noErrors(t), isTrue);
  });
}

bool noErrors(WidgetTester t) {
  final e = t.takeException();
  if (e != null) {
    final text = e.toString().replaceAll(RegExp(r'\s+'), ' ');
    // ignore: avoid_print
    print("EXCEPTION: $text");
  }
  return e == null;
}
