# 03 — Code Quality Audit (Phase 3)

Date: 2026-12-06 · Scope: all 33 Dart files in `lib/` (7,402 lines) read in full; tests skimmed. **No application code was changed in this phase.**

Evidence labels: **[EXEC]** reproduced by running code · **[CODE]** established by reading code (and plugin source where noted) · **[DEVICE]** logic is clear from code but needs a real Android device to confirm. Nothing here is claimed fixed.

## Files inspected
`main.dart`, `config/app_config.dart`, `models/habit.dart`, `services/{habit_repository, habit_storage_service, settings_service, backup_service, notification_service, sample_data}.dart`, `screens/{main_navigation, home, add_habit, stats, streaks, settings}_screen.dart`, `widgets/{activity_strip, backup_dialog, color_picker, font_picker, habit_card, heatmap_grid, icon_picker, past_date_log_sheet}.dart`, `theme/{app_colors, app_fonts, app_theme, icon_registry}.dart`. Plus `flutter_local_notifications 18.0.1` Android source for exact-alarm behaviour.

## What is good
Controllers in `AddHabitScreen` and the restore dialog are disposed; `mounted`/`context.mounted` is checked after most awaits; backup validation is done fully before any state changes; progress is rejected for future/pre-creation dates; `ListView`-style lazy lists (`SliverList.separated`) are used; there are no timers, streams or animation controllers to leak; state management is simple and consistent.

## Findings

### HIGH
**H1 — Reminders crash/hang when exact-alarm permission is missing [CODE + plugin source, DEVICE to confirm].**
`notification_service.dart:254-264, 332-342, 483-492` schedules with `AndroidScheduleMode.exactAllowWhileIdle`. The plugin throws `exact_alarms_not_permitted` when `canScheduleExactAlarms()` is false (`FlutterLocalNotificationsPlugin.java:758-761, 2262`). On Android 14+ this permission is denied by default for new installs, and the user can revoke it. The app ignores the result of `requestExactAlarmPermission()` (`settings_screen.dart:164,191`; `add_habit_screen.dart:949`) and no scheduling call is wrapped in try/catch. Consequences: (a) toggling reminders on without granting it throws after the setting is already persisted; (b) `HabitRepository.load()` (`habit_repository.dart:34-38`) can throw before `_isLoading = false`, leaving the Home screen on a **permanent spinner at every launch**; (c) `addHabit/updateHabit` throw after the habit is already in memory, so the screen stays open and a second tap creates a **duplicate** (see M1). Also: `SCHEDULE_EXACT_ALARM` is a Play-restricted permission (Phase 8). *Needs a decision:* fall back to inexact scheduling (no permission needed) or catch-and-degrade.

**H2 — Google Fonts need internet, but the release app has no INTERNET permission [CODE, DEVICE to confirm].**
`theme/app_fonts.dart` loads 8 families through `GoogleFonts.*`, which downloads font files at runtime. `pubspec.yaml` declares no font assets, and `INTERNET` exists only in the debug/profile manifests. In a release build the downloads cannot succeed, so the font picker and the entire themed typography fall back to the default font — a difference that **does not appear in debug testing**. Options: bundle the fonts as assets (offline, best for a "privacy-first" app; adds OFL font files) or add `INTERNET` (then the Data-safety/privacy text must disclose requests to Google's font servers). Needs a decision.

**H3 — Corrupt or crafted data can make the app unusable, and backup validation lets it through [EXEC].**
Probes run against the real code:
- `selectedDays: ["a"]` **passes** `validateBackupJson`; the lazy `.cast<int>()` (`habit.dart:309`) then throws `_TypeError` on first use *and* when saving (`jsonEncode`) — a restored habit like this breaks rendering and persistence.
- `fontWeightIndex: 99` **passes** validation; `habit_card.dart:62` does `FontWeight.values[index]` → `RangeError` on the Home screen. Once stored, it fails on every launch.
- Duplicate habit ids pass validation (collide in `updateHabit`/notification ids).
- An absurd 100,000-character name and invalid reminder times (`"99:99"`) pass validation.
- `HabitStorageService.loadHabits()` has no error handling: corrupt stored JSON throws `FormatException`; **one** malformed habit throws `_TypeError` and loses access to all habits. In `load()` this also leaves `_isLoading = true` forever.
Fix direction: strict per-field validation in `Habit.fromJson` (eager list conversion, range checks, id uniqueness, length limits), skip/quarantine bad records instead of failing everything, and try/catch around `load()`.

### MEDIUM
**M1 — Double submit creates duplicate habits [CODE].** `_saveHabit` (`add_habit_screen.dart:261-317`) has no in-flight guard. `addHabit` awaits storage and notification sync before the screen pops, so a second tap on "Create Habit" generates a new `Uuid().v4()`. Same pattern: the restore "Confirm Overwrite" button (`backup_dialog.dart:464-472`) can run two restores concurrently.

**M2 — Settings screen shows stale values after Restore or per-habit reminder enabling [CODE].** `SettingsScreen` copies settings into local fields once in `initState` (`settings_screen.dart:21-37`), and `MainNavigation` keeps it alive in an `IndexedStack`. `BackupService.restoreBackup` and `add_habit_screen.dart:966-970` change `SettingsService` directly, so the toggles/name/time displayed no longer match real settings. Restoring a backup with `remindersEnabled: true` also never requests notification permission.

**M3 — DST bugs in date arithmetic [CODE, needs a DST-timezone device to demonstrate].** Dates are stepped with `subtract(Duration(days: n))` / `add(Duration(days:1))` on local midnights (`habit.dart:190,197,245`, `heatmap_grid.dart:42,119`, `activity_strip.dart:24`, `sample_data.dart:60`). Across a DST change that lands on 23:00/01:00 of the wrong day, so the week heatmap can show a repeated/shifted day number and weekday-specific streaks can skip a day. `bestStreak`'s `day.difference(previous).inDays == 1` (`habit.dart:221`) is 0 across a spring-forward day, breaking a streak that should continue. India has no DST (dev unaffected), but Play users in the US/EU/etc. will be. Fix: calendar arithmetic with `DateTime(y, m, d ± n)`.

**M4 — Streak/stat computation is O(days × history) and runs in `build` [CODE].** `entryFor` is a linear scan; `currentStreak` walks back day-by-day calling it, and is evaluated several times per frame (HabitCard, Stats, and inside the Streaks sort comparator, `streaks_screen.dart:14`). All four tabs are built at once (`IndexedStack`), so every habit change recomputes every screen. Fine for weeks of data; likely to jank with years of history. To be measured on a device in Phase 5 (no numbers yet).

**M5 — Backup is clipboard-only and unbounded [CODE, DEVICE to confirm].** Export copies the full pretty-printed JSON to the clipboard (`backup_dialog.dart:134`). Large histories can exceed Android's ~1 MB Binder transaction limit for clipboard data, so the **only** export path may fail for heavy users. The export dialog also rebuilds the whole JSON on every `build`. Privacy: habit history sits in the system clipboard visible to other apps/keyboards on some Android versions. Restore re-validates the whole text on every keystroke (`onChanged`), blocking the UI thread for big pastes.

**M6 — Mojibake in user-facing text [CODE, exact lines].** `add_habit_screen.dart:329` (delete dialog shows `â€œ…â€`), `:743` and `:1203` (`â€”`) — UTF-8 was mis-decoded. Visible in the Delete dialog and two info notes. Trivial fix, high visibility.

**M7 — Unhandled async errors and no global error handling [CODE].** Repository calls from taps are not awaited (`home_screen.dart:164,175`; `past_date_log_sheet.dart:133,211…`), `HabitRepository()..load()` is not awaited or caught, and `main()` installs no `FlutterError.onError`/`PlatformDispatcher.onError`. Failures from H1/H3 surface as silent log lines. The startup error screen prints raw `snapshot.error` to the user.

**M8 — First-launch sample data inconsistencies [CODE].** `buildSampleHabits()` creates habits with `createdAt = now` but back-fills history for the previous 6 days. Those days are "before creation": ignored by `currentStreak` yet counted by `bestStreak` and "Logged days" (`habit.dart:182, 206`), producing inconsistent numbers. Real users also start with 4 fake habits and fake history they must delete — confirm this is intended product behaviour.

**M9 — "Year" heatmap shows 14 weeks (98 days) [CODE].** `heatmap_grid.dart:117-118`. Label/behaviour mismatch.

**M10 — Notification scheduling race [CODE].** `syncAllHabitNotifications` = cancel-all-pending then re-create, with no lock; two overlapping calls (e.g. quick edits, restore + toggle) can cancel reminders the other call just scheduled. The missed-habit check-in is scheduled for *today only* and is re-armed only when the app runs/changes data, so it will not fire on days the app isn't opened — verify this matches intent.

### LOW
- **L1** `AppConfig.appVersion = '0.1.0'` is shown in Settings while `pubspec` says `1.0.0+1`. Single source of truth needed (adds `package_info_plus`, or keep a constant in sync).
- **L2** `settings_screen.dart:147` uses `context` after an `await` (the one analyzer lint that is real; guard with `mounted`). `_editUserName` creates a `TextEditingController` that is never disposed; names have no length limit.
- **L3** Android back on step ≥1 of the add-habit Stepper leaves the screen and discards the form (no `PopScope`); no unsaved-changes prompt.
- **L4** Add-habit validation has no upper bounds (target value, name/unit/custom-schedule length); `tz.local` falls back to UTC silently if the device timezone cannot be read (reminders at wrong times).
- **L5** Notification small icon uses `@mipmap/ic_launcher` although `res/drawable/ic_notification.xml` exists (likely unused); status-bar icons may render as a white square on some devices.
- **L6** `SettingsService`/`NotificationService` are untestable singletons; `HabitRepository.habits` exposes mutable `Habit` objects, so callers can mutate state without notifying.
- **L7** `restoreBackup` is documented as atomic but writes settings first, then habits; if notification sync throws after habits are saved it reports "failed" although data was replaced.

### INFORMATIONAL
- The 35 analyzer infos (30 deprecated API uses, 4 `_`/`__`, 1 context lint) are mechanical to fix: `withOpacity`→`withValues`, `.value`→`toARGB32()`, `MaterialState*`→`WidgetState*`, `dialogBackgroundColor`→`DialogThemeData`. Flutter 3.50 additionally deprecates `package:flutter/material.dart` in favour of `material_ui` (+21 infos); migrating is optional and should be a deliberate separate decision.
- `cupertino_icons` is declared but unused. The `test`-notification channel and "Send test notification" ship in production.
- Dark theme only. Fonts, spacing and colours are hard-coded inline in many widgets (maintainability, not a defect).

## Proposed fix order (not yet applied — awaiting approval)
1. **H3** hardening of `Habit.fromJson`, backup validation, storage/`load()` error handling (no behaviour change for valid data).
2. **H1** catch exact-alarm failure at the scheduling layer. *Behavioural choice:* degrade to inexact reminders (recommended) vs. require the permission.
3. **M1** in-flight guards on save/restore/reset; **M2** refresh Settings state; **M6** fix mojibake; **L2** mounted guard; **M7** global error hooks.
4. **M3** calendar-safe date arithmetic with unit tests using injectable "now".
5. **H2** fonts: bundle vs. permission — *needs your/your sister's decision*.
6. Mechanical deprecation fixes (30+4+1 analyzer infos).
7. M4/M5/M10 after Phase 5 measurements on a device.

## Not verified
Nothing in this phase was run on an Android device or emulator; H1, H2, M3, M5 are code-evidence only and are marked for physical-device validation in `04_EDGE_CASE_TEST_MATRIX.md` and the handover.
