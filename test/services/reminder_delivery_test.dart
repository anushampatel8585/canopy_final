import 'package:canopy/models/habit.dart';
import 'package:canopy/services/notification_service.dart';
import 'package:canopy/services/settings_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final calls = <MethodCall>[];

  // The timezone plugin is not mocked, so the service works in UTC here.
  String hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';

  final habit = Habit.fromJson({
    'id': 'a',
    'name': 'Water',
    'iconKey': 'star',
    'colorValue': 0xFF5FD8C9,
    'fontFamilyKey': 'modernSans',
    'createdAt': '2026-01-01T00:00:00.000',
  });

  List<Object?> cancelled() => [
    for (final c in calls)
      if (c.method == 'cancel') (c.arguments as Map)['id'],
  ];
  bool scheduled() => calls.any((c) => c.method == 'zonedSchedule');

  setUp(() async {
    calls.clear();
    SharedPreferences.setMockInitialValues({});
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'initialize' ? true : null;
        });
    await SettingsService().init();
    await SettingsService().setMissedHabitAlertsEnabled(true);
  });

  test('a due but undelivered check-in is not cancelled', () async {
    final now = DateTime.now().toUtc();
    final due = DateTime.utc(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    );
    await SettingsService().setEveningCheckinTime(hhmm(due));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('canopy_checkin_due_v1', due.millisecondsSinceEpoch);

    await NotificationService().scheduleMissedHabitCheckin([habit]);

    expect(cancelled(), isEmpty);
    expect(scheduled(), isFalse);
  });

  test('changing the time to a past one cancels the old alert', () async {
    final now = DateTime.now().toUtc();
    await SettingsService().setEveningCheckinTime(hhmm(now));

    await NotificationService().scheduleMissedHabitCheckin([habit]);

    expect(cancelled(), [999000]);
    expect(scheduled(), isFalse);
  });

  test('turning the alert off still cancels it', () async {
    await SettingsService().setMissedHabitAlertsEnabled(false);
    await NotificationService().scheduleMissedHabitCheckin([habit]);
    expect(cancelled(), [999000]);
  });

  test('which habit reminders may still be on the way', () {
    final now = DateTime(2026, 12, 7, 15, 36); // a Monday
    bool waiting(String time, [int weekday = 0]) =>
        NotificationService.isAwaitingDelivery(time, weekday, now);

    expect(waiting('15:35'), isTrue);
    expect(waiting('14:00'), isTrue);
    expect(waiting('13:00'), isFalse);
    expect(waiting('15:40'), isFalse);
    expect(waiting('15:35', DateTime.monday), isTrue);
    expect(waiting('15:35', DateTime.tuesday), isFalse);
    expect(
      NotificationService.isAwaitingDelivery(
        '23:55',
        DateTime.sunday,
        DateTime(2026, 12, 7, 0, 5),
      ),
      isTrue,
    );
  });
}
