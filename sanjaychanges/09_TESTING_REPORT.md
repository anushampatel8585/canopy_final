# 09 — Testing Report

Date: 2026-12-07. Flutter 3.50.2 / Dart 3.14.2.

## 1. Automated results (all executed; numbers are from real runs)
| Check | Result |
|---|---|
| `flutter test` | **113 tests, all pass** (baseline before this audit: ~19 tests) |
| `flutter test --coverage` | **76.8 % line coverage** (2,094 / 2,727 lines); baseline was ≈ 48 % |
| `flutter analyze` | 0 errors, 0 warnings; **27 infos**, all `deprecated_member_use` for `package:flutter/material.dart` → `material_ui` (framework migration, deliberately deferred; not a behaviour risk) |
| `dart format` | applied to `lib/` and `test/` (reformatted ~32 files — formatting only, but it inflates the Git diff) |
| Debug APK (3 ABIs) | built, 150.9 MB; installed on x86_64 emulator earlier |
| Profile APK x86_64 (33 MB) and arm64 (32 MB) | built; installed and run on emulator and on a physical OnePlus phone |
| **Release App Bundle** `app-release.aab` | **built, 53.8 MB, unsigned** (no signing key exists by design); contains 24 font files + 8 OFL licences; no signature entries |

Build warning still present: javac `source/target value 8 is obsolete` (originates in a plugin; harmless today, not traced).

## 2. Test inventory (new/changed in this audit)
| File | Focus | Tests |
|---|---|---|
| `test/models/habit_parsing_test.dart` | hardened JSON parsing (lists, font index, reminder times, duplicates, clipping, targets) | 12 |
| `test/models/habit_behavior_test.dart` | current/best streak, scheduling, goal types, JSON round-trip, **date-index cache never stale**, **3-year × 10-habit performance guard** | 21 |
| `test/services/hardening_test.dart` | storage tolerance, repository load, backup limits, settings validation | 11 |
| `test/services/timezone_resolution_test.dart` | `Asia/Calcutta` → Kolkata, alias targets exist, offset fallback, UTC last resort | 5 |
| `test/theme/fonts_test.dart` | font registry, pubspec assets, licences | 5 |
| `test/screens/screens_test.dart` | Add-habit double-submit guard, save failure, Settings refresh, licences tile | 5 |
| `test/widgets/app_flows_test.dart` | HabitCard callbacks, Home empty/list/toggle, Stats+Streaks with 0/1/6×3-year habits, 4-tab navigation, 2× font | 6 |
| `test/widgets/small_screen_test.dart` | 360×640 at text scale 1.0/1.5/2.0 across all tabs (real fonts loaded) | 3 |
| `test/widgets/day_change_test.dart` | refresh on app resume, refresh at midnight timer, timer/observer cleanup | 3 |
| `test/widgets/backup_dialog_test.dart` | export → clipboard JSON valid; invalid JSON blocked; two-step restore replaces data; paste; edit cancels confirm; reset | 7 |
| `test/widgets/past_date_sheet_test.dart` | past-day logging, clamping, never negative, Clear log, before-creation rejected | 8 |
| `test/helpers/load_fonts.dart` | loads bundled fonts so layout tests measure like the real app | helper |

Existing tests kept: backup service (11), notification service (6), past-date logging (9), smoke test (1). Total: 113 (111 test declarations; the small-screen test runs at 3 text scales).

## 3. Coverage by area (honest view)
Strong (≥ 90 %): model (98 %), settings service (100 %), sample data, streaks screen, stats screen (93 %), habit card (92 %), fonts/theme, navigation (100 %).
Weak: **`notification_service.dart` 22 %** (scheduling needs the real Android plugin — verified on a device instead, see §4), `heatmap_grid` 42 %, `main.dart` 45 %, `settings_screen` 55 %, `add_habit_screen` 61 %, `app_config` 0 % (constant).
Coverage percentage is a guide, not proof of correctness.

## 4. Real-device verification (OnePlus CPH2613, Android 16, arm64, 120 Hz) — DEVICE
| Check | Result |
|---|---|
| Install of profile build | Success |
| Cold start (`am start -W` TotalTime, 3 runs) | 882 ms, 669 ms, 717 ms |
| Rendering | Impeller/Vulkan; bundled fonts displayed; correct date (Monday, December 7) and greeting |
| Timezone | Device reports `Asia/Kolkata`; no timezone errors in logcat |
| Frame timeline during scripted scrolling + tab switches (389 frames) | UI thread median 1.6 ms, p99 3.9 ms, max 6.8 ms, **0 frames > 16.6 ms**; raster median 4.6 ms, p99 7.2 ms, 1 frame of 388 over 16.6 ms (22 ms) |
| Runtime notification permission | Real Android prompt appeared when enabling alerts; after the user allowed it, app importance changed NONE → DEFAULT |
| **Notification delivery** | "Send test notification" posted a high-importance notification (title "CANOPY", "Notifications are working.") — confirmed present in the system notification list |
| **Scheduled reminder** | Evening alert registered as an `RTC_WAKEUP` alarm for 15:00 UTC = **20:30 IST**, via the plugin's receiver, with a 1-hour inexact window (confirms no exact-alarm use). **Actual firing at 20:30 not yet observed.** |
| Restore dialog layout on the phone | No overflow; fits with ≈ 75 px spare (made flexible as a safeguard) |

Limits: one phone, one Android version, profile (not release) build, dataset of 4 sample habits; no large-data run on the phone; no battery/thermal measurement; emulator raster numbers (software GPU) are not meaningful and are not used.

## 5. Bugs found by testing (all fixed — details in 11)
1. Reminders on `Asia/Calcutta` devices fell back to UTC (5.5 h off) — found on the emulator.
2. Streak/heatmap maths took **163 s** for 10 habits × 3 years — found by the large-data test; now ≈ 1.9 s (≈ 85× faster).
3. Home and Stats showed yesterday's date after midnight / resume — reported by the user, reproduced on the emulator, fixed.
4. Stats header and Home header `Row`s could not shrink (long habit names, large fonts) — fixed.
5. A leftover debug override in one of my own tests had been hiding layout errors — removed (caught during review).

## 6. Not tested (must be done before production)
Release-signed build on a device; the 20:30 alert actually firing; reminders after reboot and after an app update; Doze/battery-optimisation behaviour on OnePlus/ColorOS; daylight-saving behaviour (needs a DST timezone); TalkBack; landscape/tablet; very large restore/export on the clipboard; Android 8–12 devices; multiple-day use.

## Update 2026-12-07 (after the audit)
`flutter test`: **141 tests, all pass**. `flutter analyze`: 0 errors, 0 warnings. Coverage was not re-measured.
New: `test/services/secure_storage_test.dart` (encryption, migration, fallback, no-overwrite, backup files).
Phone (profile builds): background evening alert and habit reminder fired; alarm survived reboot and app update; first-open permission prompt; Don't allow keeps the app running and switching a reminder on asks again; migration to encrypted storage; share sheet and file picker open.
Also verified with the final code: the 'enable notifications in device settings' message after a second denial; encrypted storage and persistence after a full restart.
Backup file save and restore: confirmed working by the tester by hand (not observed by the audit tooling).
Still not tested: a real encryption-key failure on a device (automated test only). This replaces the 'after reboot and after an app update' gap above.

Release build (debug-key signed, test only): opens with existing data; test notification shown; evening alert due 15:47 delivered by 15:48 after the app was reopened and a habit logged at 15:47:24. Habit-reminder part of the same fix: automated tests only.

Release build, habit reminder: set for 16:00 on one habit, app closed, delivered by 16:00:58.
