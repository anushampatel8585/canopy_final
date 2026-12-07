import 'package:canopy/screens/home_screen.dart';
import 'package:canopy/services/habit_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  const title = "Your habits couldn't be opened";
  var broken = true;

  setUp(() {
    broken = true;
    SharedPreferences.setMockInitialValues({
      'canopy_habits_encrypted_v1': true,
    });
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (broken) throw PlatformException(code: 'keystore');
          return call.method == 'read' ? '[]' : null;
        });
  });

  testWidgets('explains a failed load and can retry', (tester) async {
    // Created inside runAsync so its futures run on the real clock.
    final repo = (await tester.runAsync(() async {
      final r = HabitRepository();
      await r.load();
      return r;
    }))!;
    expect(repo.loadFailed, isTrue);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: repo,
        child: const MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    expect(find.text(title), findsOneWidget);
    expect(find.text('No habits yet'), findsNothing);
    expect(find.byIcon(Icons.add_rounded), findsNothing);

    broken = false;
    await tester.runAsync(() async {
      await tester.tap(find.text('Try again'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(repo.loadFailed, isFalse);
    expect(find.text(title), findsNothing);
  });

  test('restoring a backup clears the failed state', () async {
    final repo = HabitRepository();
    await repo.load();
    expect(repo.loadFailed, isTrue);
    await repo.replaceHabits([]);
    expect(repo.loadFailed, isFalse);
  });
}
