import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/habit.dart';
import 'settings_service.dart';

/// Reminders use inexact scheduling on purpose: it needs no special
/// permission (exact alarms are denied by default on Android 14+ and are a
/// Play-restricted permission) and may fire a few minutes late in Doze.
class NotificationService {
  NotificationService();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _platformAvailable = false;

  static const int _missedHabitCheckinId = 999000;
  static const String _checkinDueKey = 'canopy_checkin_due_v1';

  /// Android may deliver an inexact alarm well after its time. Rescheduling in
  /// that gap silently drops it, so such reminders are left in place.
  static const Duration _deliveryGrace = Duration(hours: 2);

  /// True if [timeString] on [weekday] (0 = every day) passed within the
  /// delivery grace, so its alert may not have arrived yet.
  @visibleForTesting
  static bool isAwaitingDelivery(String timeString, int weekday, DateTime now) {
    final parts = timeString.split(':');
    if (parts.length != 2) return false;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return false;

    var due = DateTime(now.year, now.month, now.day, hour, minute);
    if (due.isAfter(now)) {
      due = DateTime(now.year, now.month, now.day - 1, hour, minute);
    }
    if (weekday != 0 && due.weekday != weekday) return false;
    return now.difference(due) <= _deliveryGrace;
  }

  static int generateNotificationId(
    String habitId,
    String timeString,
    int weekday,
  ) {
    int hash = 0;
    final String source = '$habitId|$timeString|$weekday';

    for (final int codeUnit in source.codeUnits) {
      hash = ((hash * 31) + codeUnit) & 0x7fffffff;
    }

    return hash;
  }

  /// Older IANA ids that Android may still report but that the `timezone`
  /// package's database does not contain (e.g. "Asia/Calcutta" on Indian
  /// devices, which previously fell back to UTC and shifted reminders by 5.5 h).
  @visibleForTesting
  static const Map<String, String> timeZoneAliases = <String, String>{
    'Asia/Calcutta': 'Asia/Kolkata',
    'Asia/Saigon': 'Asia/Ho_Chi_Minh',
    'Asia/Katmandu': 'Asia/Kathmandu',
    'Europe/Kiev': 'Europe/Kyiv',
    'Asia/Dacca': 'Asia/Dhaka',
    'Asia/Thimbu': 'Asia/Thimphu',
    'Asia/Ulan_Bator': 'Asia/Ulaanbaatar',
    'Pacific/Samoa': 'Pacific/Pago_Pago',
    'Atlantic/Faeroe': 'Atlantic/Faroe',
  };

  /// Finds the best location for [name]: exact, then alias, then any zone
  /// whose current UTC offset equals [fallbackOffset] (default: the device's),
  /// and finally UTC.
  @visibleForTesting
  static tz.Location resolveLocation(String name, {Duration? fallbackOffset}) {
    for (final candidate in <String>[name, timeZoneAliases[name] ?? '']) {
      if (candidate.isEmpty) continue;
      try {
        return tz.getLocation(candidate);
      } catch (_) {}
    }
    final offsetMs =
        (fallbackOffset ?? DateTime.now().timeZoneOffset).inMilliseconds;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final location in tz.timeZoneDatabase.locations.values) {
      if (location.timeZone(now).offset == offsetMs) return location;
    }
    return tz.UTC;
  }

  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();

    try {
      final timeZoneInfo = await FlutterTimezone.getLocalTimezone();
      final String timeZoneName = timeZoneInfo.identifier;

      try {
        tz.setLocalLocation(resolveLocation(timeZoneName));
      } catch (e) {
        debugPrint('Could not set timezone "$timeZoneName": $e');
      }
    } catch (e) {
      debugPrint('Could not read device timezone: $e');
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings =
        InitializationSettings(android: androidSettings);

    try {
      await _notifications.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationResponse,
      );

      _platformAvailable = true;
    } catch (e) {
      _platformAvailable = false;
      debugPrint('Notification plugin unavailable: $e');
    }

    _initialized = true;
  }

  Future<bool> requestNotificationPermission() async {
    await init();

    if (!_platformAvailable) {
      return false;
    }

    final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidPlugin == null) {
      return false;
    }

    final bool? granted = await androidPlugin.requestNotificationsPermission();

    return granted ?? false;
  }

  Future<void> sendTestNotification() async {
    await init();

    if (!_platformAvailable) {
      debugPrint('Test notification skipped: plugin unavailable.');
      return;
    }

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'canopy_test_channel',
          'CANOPY Test Notifications',
          channelDescription: 'Test notifications from CANOPY.',
          importance: Importance.high,
          priority: Priority.high,
        );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await _notifications.show(
      999999,
      'CANOPY',
      'Notifications are working.',
      notificationDetails,
    );
  }

  Future<void> scheduleHabitReminders(
    Habit habit, {
    Set<int> keep = const <int>{},
  }) async {
    await init();

    if (!_platformAvailable) {
      debugPrint(
        'Skipping reminder scheduling for "${habit.name}": '
        'notification plugin unavailable.',
      );
      return;
    }

    // The global switch must override per-habit reminder settings.
    if (!SettingsService().remindersEnabled ||
        !habit.reminderEnabled ||
        habit.reminderTimes.isEmpty) {
      await cancelHabitReminders(habit);
      return;
    }

    await cancelHabitReminders(habit, keep: keep);

    switch (habit.frequencyType) {
      case FrequencyType.specificDays:
        for (final int weekday in habit.selectedDays) {
          for (final String timeString in habit.reminderTimes) {
            if (keep.contains(
              generateNotificationId(habit.id, timeString, weekday),
            )) {
              continue;
            }
            await _scheduleWeeklyHabitReminder(habit, timeString, weekday);
          }
        }
        break;

      case FrequencyType.daily:
        for (final String timeString in habit.reminderTimes) {
          if (keep.contains(
            generateNotificationId(habit.id, timeString, 0),
          )) {
            continue;
          }
          await _scheduleDailyHabitReminder(habit, timeString);
        }
        break;

      case FrequencyType.custom:
      case FrequencyType.noFixedFrequency:
        // These modes do not define machine-readable weekdays. Their reminder
        // times are daily nudges, as explained in the schedule UI.
        for (final String timeString in habit.reminderTimes) {
          if (keep.contains(
            generateNotificationId(habit.id, timeString, 0),
          )) {
            continue;
          }
          await _scheduleDailyHabitReminder(habit, timeString);
        }
        break;
    }
  }

  Future<void> _scheduleDailyHabitReminder(
    Habit habit,
    String timeString,
  ) async {
    final List<String> parts = timeString.split(':');

    if (parts.length != 2) {
      return;
    }

    final int? hour = int.tryParse(parts[0]);
    final int? minute = int.tryParse(parts[1]);

    if (hour == null || minute == null) {
      return;
    }

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return;
    }

    final int notificationId = generateNotificationId(habit.id, timeString, 0);

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);

    tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (!scheduledDate.isAfter(now)) {
      // Calendar arithmetic (not +24h) so DST changes cannot shift the time.
      scheduledDate = tz.TZDateTime(
        tz.local,
        scheduledDate.year,
        scheduledDate.month,
        scheduledDate.day + 1,
        hour,
        minute,
      );
    }

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'canopy_habit_reminders',
          'CANOPY Habit Reminders',
          channelDescription: 'Reminders for CANOPY habits.',
          importance: Importance.high,
          priority: Priority.high,
        );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await _notifications.zonedSchedule(
      notificationId,
      habit.name,
      'Time to work on your habit.',
      scheduledDate,
      notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> _scheduleWeeklyHabitReminder(
    Habit habit,
    String timeString,
    int weekday,
  ) async {
    final List<String> parts = timeString.split(':');

    if (parts.length != 2) {
      return;
    }

    final int? hour = int.tryParse(parts[0]);
    final int? minute = int.tryParse(parts[1]);

    if (hour == null || minute == null) {
      return;
    }

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return;
    }

    if (weekday < DateTime.monday || weekday > DateTime.sunday) {
      return;
    }

    final int notificationId = generateNotificationId(
      habit.id,
      timeString,
      weekday,
    );

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);

    int daysUntil = weekday - now.weekday;

    if (daysUntil < 0) {
      daysUntil += 7;
    }

    tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + daysUntil,
      hour,
      minute,
    );

    if (!scheduledDate.isAfter(now)) {
      scheduledDate = tz.TZDateTime(
        tz.local,
        scheduledDate.year,
        scheduledDate.month,
        scheduledDate.day + 7,
        hour,
        minute,
      );
    }

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'canopy_habit_reminders',
          'CANOPY Habit Reminders',
          channelDescription: 'Reminders for CANOPY habits.',
          importance: Importance.high,
          priority: Priority.high,
        );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await _notifications.zonedSchedule(
      notificationId,
      habit.name,
      'Time to work on your habit.',
      scheduledDate,
      notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelHabitReminders(
    Habit habit, {
    Set<int> keep = const <int>{},
  }) async {
    await init();

    if (!_platformAvailable) {
      return;
    }

    for (final String timeString in habit.reminderTimes) {
      final int dailyId = generateNotificationId(habit.id, timeString, 0);

      if (!keep.contains(dailyId)) await _notifications.cancel(dailyId);

      for (
        int weekday = DateTime.monday;
        weekday <= DateTime.sunday;
        weekday++
      ) {
        final int weeklyId = generateNotificationId(
          habit.id,
          timeString,
          weekday,
        );

        if (!keep.contains(weeklyId)) await _notifications.cancel(weeklyId);
      }
    }
  }

  Future<void> cancelAllHabitReminders(List<Habit> habits) async {
    for (final habit in habits) {
      await cancelHabitReminders(habit);
    }
  }

  Future<void> syncAllHabitNotifications(List<Habit> habits) async {
    await init();

    if (!_platformAvailable) {
      return;
    }

    // Reconcile from the current repository state. This removes stale IDs
    // left by deleted habits or older reminder-time configurations before
    // recreating reminders for habits that still exist.
    // Reminders that are due but possibly not delivered yet stay untouched.
    final keep = await _awaitingDelivery(habits);
    await cancelAllPendingHabitReminderNotifications(keep: keep);

    // The global switch controls ordinary habit reminders only. The missed-
    // habit check-in has its own setting and is intentionally untouched.
    if (!SettingsService().remindersEnabled) {
      return;
    }

    for (final Habit habit in habits) {
      try {
        await scheduleHabitReminders(habit, keep: keep);
      } catch (e) {
        // One habit failing to schedule must not stop the others.
        debugPrint('Could not schedule reminders for "${habit.name}": $e');
      }
    }
  }

  /// Ids of already-scheduled reminders whose time has only just passed.
  Future<Set<int>> _awaitingDelivery(List<Habit> habits) async {
    if (!SettingsService().remindersEnabled) return <int>{};

    final pending = await _notifications.pendingNotificationRequests();
    final pendingIds = pending.map((request) => request.id).toSet();
    final now = DateTime.now();
    final result = <int>{};

    for (final habit in habits) {
      if (!habit.reminderEnabled) continue;
      final weekdays = habit.frequencyType == FrequencyType.specificDays
          ? habit.selectedDays
          : const <int>[0];
      for (final time in habit.reminderTimes) {
        for (final weekday in weekdays) {
          final id = generateNotificationId(habit.id, time, weekday);
          if (pendingIds.contains(id) &&
              isAwaitingDelivery(time, weekday, now)) {
            result.add(id);
          }
        }
      }
    }
    return result;
  }

  /// Cancels every pending ordinary habit reminder, including stale IDs left
  /// behind by earlier edits. The missed-habit check-in and test notification
  /// are deliberately preserved because they are separate notification types.
  Future<void> cancelAllPendingHabitReminderNotifications({
    Set<int> keep = const <int>{},
  }) async {
    await init();
    if (!_platformAvailable) return;

    final pending = await _notifications.pendingNotificationRequests();
    for (final request in pending) {
      if (request.id == _missedHabitCheckinId ||
          request.id == 999999 ||
          keep.contains(request.id)) {
        continue;
      }
      await _notifications.cancel(request.id);
    }
  }

  Future<void> scheduleMissedHabitCheckin(List<Habit> habits) async {
    await init();

    if (!_platformAvailable) {
      return;
    }

    Future<void> cancel() => _notifications.cancel(_missedHabitCheckinId);

    final settings = SettingsService();
    if (!settings.missedHabitAlertsEnabled) return cancel();

    final today = DateTime.now();
    final List<Habit> incompleteHabits = habits.where((habit) {
      return habit.isScheduledOn(today) && !habit.isCompletedOn(today);
    }).toList();

    if (incompleteHabits.isEmpty) {
      return cancel();
    }

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);

    final timeParts = settings.eveningCheckinTime.split(':');
    if (timeParts.length != 2) return cancel();
    final hour = int.tryParse(timeParts[0]);
    final minute = int.tryParse(timeParts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return cancel();
    }

    final tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    final prefs = await SharedPreferences.getInstance();
    if (!scheduledDate.isAfter(now)) {
      // The alert for exactly this time may still be on its way.
      if (prefs.getInt(_checkinDueKey) ==
          scheduledDate.millisecondsSinceEpoch) {
        return;
      }
      return cancel();
    }

    await cancel();

    final names = incompleteHabits
        .take(3)
        .map((habit) => habit.name)
        .join(', ');
    final remaining =
        incompleteHabits.length - incompleteHabits.length.clamp(0, 3);
    final String body = remaining > 0
        ? '$names and $remaining more still need attention today.'
        : 'Still to complete: $names';

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'canopy_missed_habits',
          'CANOPY Missed Habit Alerts',
          channelDescription: 'Evening reminders for incomplete CANOPY habits.',
          importance: Importance.high,
          priority: Priority.high,
        );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    try {
      await _notifications.zonedSchedule(
        _missedHabitCheckinId,
        'CANOPY Check-in',
        body,
        scheduledDate,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      await prefs.setInt(
        _checkinDueKey,
        scheduledDate.millisecondsSinceEpoch,
      );
    } catch (e) {
      debugPrint('Could not schedule the evening check-in: $e');
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    debugPrint('Notification tapped. Payload: ${response.payload}');
  }
}
