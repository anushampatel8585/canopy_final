import 'package:canopy/main.dart';
import 'package:canopy/screens/settings_screen.dart';
import 'package:canopy/screens/tutorial_screen.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/services/settings_service.dart';
import 'package:canopy/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/load_fonts.dart';

Future<void> pumpTutorial(
  WidgetTester t, {
  required VoidCallback onFinished,
  Size size = const Size(1080, 2400),
  double dpr = 2.5,
  double textScale = 1.0,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(
          c,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: w!,
      ),
      home: TutorialScreen(onFinished: onFinished),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> next(WidgetTester t) async {
  await t.tap(find.byKey(const Key('tutorial_next')));
  await t.pumpAndSettle();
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

  testWidgets('walks all 8 pages and finishes exactly once', (t) async {
    var finished = 0;
    await pumpTutorial(t, onFinished: () => finished++);
    expect(find.text('Welcome to CANOPY'), findsOneWidget);
    expect(find.byKey(const Key('tutorial_skip')), findsOneWidget);
    for (final title in [
      'Add a habit',
      'Log your day',
      'Build a streak',
      'See the big picture',
      'Gentle reminders',
      'Your data stays yours',
      'You are ready',
    ]) {
      await next(t);
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('Get started'), findsOneWidget);
    expect(find.byKey(const Key('tutorial_skip')), findsNothing);
    expect(finished, 0);
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    expect(finished, 1);
  });

  testWidgets('Skip finishes immediately; Back returns to the previous page', (
    t,
  ) async {
    var finished = 0;
    await pumpTutorial(t, onFinished: () => finished++);
    await next(t);
    expect(find.text('Add a habit'), findsOneWidget);
    await t.tap(find.byKey(const Key('tutorial_back')));
    await t.pumpAndSettle();
    expect(find.text('Welcome to CANOPY'), findsOneWidget);
    await t.tap(find.byKey(const Key('tutorial_skip')));
    expect(finished, 1);
  });

  testWidgets('swiping moves between pages', (t) async {
    await pumpTutorial(t, onFinished: () {});
    await t.drag(find.byType(PageView), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(find.text('Add a habit'), findsOneWidget);
  });

  testWidgets('step chips explain the real 7 steps', (t) async {
    await pumpTutorial(t, onFinished: () {});
    await next(t);
    expect(find.textContaining('Drink water'), findsOneWidget);
    await t.tap(find.byKey(const Key('tutorial_step_5')));
    await t.pumpAndSettle();
    expect(find.textContaining('Optional'), findsOneWidget);
    expect(find.textContaining('Preview & Confirm'), findsOneWidget);
  });

  testWidgets('log demo: counter clamps at 0 and at the goal', (t) async {
    await pumpTutorial(t, onFinished: () {});
    await next(t);
    await next(t);
    expect(find.text('0 / 8 glasses'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Remove a glass'));
    await t.pump();
    expect(find.text('0 / 8 glasses'), findsOneWidget, reason: 'not below 0');
    for (var i = 0; i < 12; i++) {
      await t.tap(find.bySemanticsLabel('Add a glass'));
      await t.pump();
    }
    expect(find.text('Goal reached ✓'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Mark meditation done'));
    await t.pump();
    expect(find.text('Completed today'), findsOneWidget);
  });

  testWidgets('streak demo follows the app rules', (t) async {
    await pumpTutorial(t, onFinished: () {});
    for (var i = 0; i < 3; i++) {
      await next(t);
    }
    String streak() =>
        t.widget<Text>(find.byKey(const Key('tutorial_streak'))).data!;
    expect(streak(), '3', reason: 'today empty keeps yesterday\'s streak');
    await t.tap(find.byKey(const Key('tutorial_day_6'))); // finish today
    await t.pump();
    expect(streak(), '4');
    await t.tap(find.byKey(const Key('tutorial_day_4'))); // break the run
    await t.pump();
    expect(streak(), '2', reason: 'only today and yesterday remain');
    await t.tap(find.byKey(const Key('tutorial_day_4')));
    await t.pump();
    expect(streak(), '4');
  });

  testWidgets('heat-map, reminder and privacy demos react to taps', (t) async {
    await pumpTutorial(t, onFinished: () {});
    for (var i = 0; i < 4; i++) {
      await next(t);
    }
    expect(find.text('Tap a square.'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Day 4, missed'));
    await t.pump();
    expect(find.textContaining('That day: missed'), findsOneWidget);

    await next(t); // reminders
    final before = t.widget<Switch>(find.byType(Switch).last).value;
    await t.tap(find.byType(Switch).last);
    await t.pump();
    expect(t.widget<Switch>(find.byType(Switch).last).value, !before);

    await next(t); // privacy
    await t.tap(find.byKey(const Key('tutorial_data_2')));
    await t.pumpAndSettle();
    expect(find.textContaining('cannot be undone'), findsOneWidget);
  });

  testWidgets('does not overflow on a 360x640 phone at 2x text, any page', (
    t,
  ) async {
    final problems = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (d) {
      final txt = d.toString().replaceAll('\\', '/');
      final m = RegExp(r'lib/[a-z_/]+\.dart:[0-9]+').firstMatch(txt)?.group(0);
      problems.add('${d.exception.toString().split("|").first} @ $m');
    };
    addTearDown(() => FlutterError.onError = previous);
    await pumpTutorial(
      t,
      onFinished: () {},
      size: const Size(720, 1280),
      dpr: 2.0,
      textScale: 2.0,
    );
    for (var i = 0; i < 7; i++) {
      await next(t);
    }
    FlutterError.onError = previous;
    expect(problems, isEmpty);
  });

  testWidgets('works with reduced motion (animations disabled)', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: true),
          child: w!,
        ),
        home: TutorialScreen(onFinished: () {}),
      ),
    );
    await t.pumpAndSettle();
    await next(t);
    expect(find.text('Add a habit'), findsOneWidget);
  });

  testWidgets('Settings → How to use CANOPY opens it and Skip returns', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider<HabitRepository>(
        create: (_) => HabitRepository(),
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('How to use CANOPY'));
    await t.pumpAndSettle();
    expect(find.text('Welcome to CANOPY'), findsOneWidget);
    await t.tap(find.byKey(const Key('tutorial_skip')));
    await t.pumpAndSettle();
    expect(find.text('Welcome to CANOPY'), findsNothing);
    expect(find.text('How to use CANOPY'), findsOneWidget);
  });

  test('tutorialSeen is remembered and is not part of backups', () async {
    SharedPreferences.setMockInitialValues({});
    final s = SettingsService();
    await s.init();
    expect(s.tutorialSeen, isFalse);
    await s.setTutorialSeen(true);
    await s.init();
    expect(s.tutorialSeen, isTrue);
    expect(s.toJson().containsKey('tutorialSeen'), isFalse);
    await s.setTutorialSeen(false); // leave the singleton clean
  });

  testWidgets('first launch shows the tour, then the real app', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await t.runAsync(() => SettingsService().setTutorialSeen(false));
    await t.pumpWidget(const CanopyApp());
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await t.pumpAndSettle();
    expect(find.text('Welcome to CANOPY'), findsOneWidget);
    await t.tap(find.byKey(const Key('tutorial_skip')));
    await t.pumpAndSettle();
    expect(find.text('Welcome to CANOPY'), findsNothing);
    expect(find.text('Home'), findsWidgets);
    await t.runAsync(() => SettingsService().setTutorialSeen(false));
  });
}
