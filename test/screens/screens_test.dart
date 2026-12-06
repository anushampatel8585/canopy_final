import 'package:canopy/models/habit.dart';
import 'package:canopy/screens/add_habit_screen.dart';
import 'package:canopy/screens/settings_screen.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/services/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SlowRepository extends HabitRepository {
  int addCalls = 0;
  @override
  Future<void> addHabit(Habit habit) async {
    addCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}

class _FailingRepository extends HabitRepository {
  @override
  Future<void> addHabit(Habit habit) async => throw Exception('storage full');
}

Widget _app(Widget child, HabitRepository repo) =>
    ChangeNotifierProvider<HabitRepository>.value(
      value: repo,
      child: MaterialApp(home: child),
    );

Future<void> _walkToLastStep(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'Read books');
  await tester.tap(find.text('Continue').hitTestable());
  await tester.pumpAndSettle();
  await tester.tap(
    find.byIcon(Icons.menu_book_rounded).first,
  ); // choose an icon
  await tester.pumpAndSettle();
  for (var i = 0; i < 5; i++) {
    await tester.tap(find.text('Continue').hitTestable());
    await tester.pumpAndSettle();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Settings screen shows values changed elsewhere (e.g. after a restore)',
    (tester) async {
      final settings = SettingsService();
      await settings.init();
      await tester.pumpWidget(
        _app(const Scaffold(body: SettingsScreen()), HabitRepository()),
      );
      await tester.pumpAndSettle();

      await settings.setUserName('Restored Name');
      await tester.pumpAndSettle();
      expect(find.text('Restored Name'), findsOneWidget);
    },
  );

  testWidgets('Settings lists the open-source licenses page', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const Scaffold(body: SettingsScreen()), HabitRepository()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Open-source licenses'), findsOneWidget);
  });

  testWidgets('double-tapping Create Habit saves exactly one habit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = _SlowRepository();
    await tester.pumpWidget(_app(const AddHabitScreen(), repo));
    await _walkToLastStep(tester);

    expect(find.text('Create Habit').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Create Habit').hitTestable());
    await tester.tap(
      find.text('Create Habit').hitTestable(),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 400));

    expect(repo.addCalls, 1);
  });

  testWidgets(
    'a failed save keeps the form open, says so, and allows a retry',
    (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _app(const AddHabitScreen(), _FailingRepository()),
      );
      await _walkToLastStep(tester);

      await tester.tap(find.text('Create Habit').hitTestable());
      await tester.pumpAndSettle();

      expect(
        find.text('Could not save this habit. Please try again.'),
        findsOneWidget,
      );
      expect(
        find.text('Create Habit').hitTestable(),
        findsOneWidget,
      ); // still on the form
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Create Habit').hitTestable(),
      );
      expect(button.onPressed, isNotNull); // retry is possible
    },
  );

  testWidgets('the delete dialog shows real quotation marks, not mojibake', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final habit = Habit(
      id: 'x',
      name: 'Walk',
      iconKey: 'walking',
      colorValue: 0xFF5FD8C9,
      fontFamilyKey: 'modernSans',
    );
    await tester.pumpWidget(
      _app(AddHabitScreen(habit: habit), HabitRepository()),
    );
    await tester.tap(find.byTooltip('Delete habit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('“Walk”'), findsOneWidget);
    expect(find.textContaining('â'), findsNothing);
  });
}
