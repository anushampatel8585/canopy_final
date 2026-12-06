import 'package:canopy/screens/main_navigation.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:canopy/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  Future<HabitRepository> pumpApp(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final repo = (await t.runAsync(() async {
      final r = HabitRepository();
      await r.load();
      return r;
    }))!;
    await t.pumpWidget(
      ChangeNotifierProvider<HabitRepository>.value(
        value: repo,
        child: MaterialApp(theme: AppTheme.dark, home: const MainNavigation()),
      ),
    );
    await t.pumpAndSettle();
    return repo;
  }

  testWidgets('screens are refreshed when the app is resumed', (t) async {
    final repo = await pumpApp(t);
    var notifications = 0;
    repo.addListener(() => notifications++);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(notifications, greaterThanOrEqualTo(1));
  });

  testWidgets('screens are refreshed by the midnight timer', (t) async {
    final repo = await pumpApp(t);
    var notifications = 0;
    repo.addListener(() => notifications++);
    await t.pump(const Duration(hours: 24, minutes: 1));
    expect(notifications, greaterThanOrEqualTo(1));
  });

  testWidgets('timer and observer are cleaned up on dispose', (t) async {
    await pumpApp(t);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(hours: 48)); // would throw if a timer leaked
  });
}
