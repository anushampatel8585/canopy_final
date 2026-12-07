# 11 — Fixes and Changelog

Date: 2026-12-07. **Nothing is committed to Git.** The working tree has ≈ 36 modified files plus new files. `dart format` reformatted ~32 files, so `git diff` is noisy (≈ +2,700 / −1,660 lines, much of it formatting); review with `git diff -w` or per-file. No UI redesign was done; visible changes are limited to what is listed here.

## A. Toolchain / build (approved by the user)
| Change | Why |
|---|---|
| Flutter SDK 3.38.3 → **3.50.2** (installed side-by-side at `C:\Users\sanja\flutter\flutter`; `C:\flutter` untouched) | project requires Dart ≥ 3.12 |
| Gradle 9.5.0, Android Gradle Plugin 9.3.1, Kotlin plugin 2.4.20 | required by Flutter 3.50 |
| `android/app/build.gradle.kts`: release signing applied **only if `android/key.properties` exists** | previously crashed the build when the file was absent; no keys created |
| `AndroidManifest.xml`: removed `SCHEDULE_EXACT_ALARM` | reminders are now inexact; avoids a restricted permission |
| `pubspec.lock`, `analysis_options.yaml` (exclude `build/**`, `android/**`) | tool-driven |

## B. Data safety and correctness
| ID | Problem | Fix |
|---|---|---|
| F1 | Corrupt/hostile stored or restored JSON could crash or brick the app (bad lists, out-of-range font index, bad reminder times, duplicate ids, huge strings/targets) | Hardened `Habit.fromJson`, `HabitStorageService` (tolerant load, keeps raw copy of unreadable data), `BackupService` limits (20 MB, 500 habits, unique ids), `SettingsService` validation |
| F2 | Reminder scheduling threw on Android 14+ without exact-alarm permission | Inexact scheduling, per-habit try/catch, serialized notification sync queue |
| F3 | **Reminders on `Asia/Calcutta` devices fell back to UTC (5.5 h off)** | `NotificationService.resolveLocation`: exact → alias table → matching UTC offset → UTC. Tested. |
| F4 | Day arithmetic used 24-hour subtraction (breaks across DST) | `addCalendarDays` calendar-safe helper |
| F5 | Sample data history started before the habit's creation date | `createdAt` aligned with history |
| F6 | Rapid double-tap "Create Habit" created two habits; Back discarded the form | `_saving` guard; `PopScope` steps back through the stepper |
| F7 | Double-tap on restore/reset could run twice; validation ran on every keystroke; export JSON built on every dialog build | Busy flags, 400 ms debounce, JSON built only on "Copy", failure message |
| F8 | **Streak / heat-map maths took 163 s for 10 habits × 3 years of daily data** (linear scan per day) | Date→entry index cached in `Habit.entryFor`, invalidated on any history change (length + first/last identity). ≈ 85× faster (1.9 s in the debug-mode test). Behaviour unchanged (first entry per date wins). |
| F9 | **Home/Stats showed yesterday's date, greeting and "today" progress after midnight or resume** | `MainNavigation` observes app lifecycle + a midnight timer and calls `HabitRepository.refreshForNewDay()`; reminders are re-armed when the day changed |

## C. Network independence / Play policy
| Change | Why |
|---|---|
| Removed `google_fonts` (runtime font downloads); bundled 8 OFL font families (24 files, ≈ 8.3 MB) + licence texts, shown on the licenses page | removes the need for `INTERNET`; consistent offline rendering |
| Release manifest has **no `INTERNET` permission** (only debug/profile manifests do) | privacy / Data safety simplicity |

## D. UI robustness (no redesign)
| Change | File |
|---|---|
| Stats card header: name `Expanded` + ellipsis, streak `Flexible` | `lib/screens/stats_screen.dart` |
| Home "Your Habits" title `Expanded` + ellipsis | `lib/screens/home_screen.dart` |
| Restore dialog "Backup JSON / Paste from Clipboard" row made flexible (was ≈ 75 px from overflowing on a 360 dp phone) | `lib/widgets/backup_dialog.dart` |
| Year heat-map shows 364 days; mojibake in the delete dialog fixed; real quotation marks | `heatmap_grid.dart`, `add_habit_screen.dart` |
| Settings screen refreshes after a restore; name edit dialog owns its controller | `settings_screen.dart` |

## E. Code hygiene
Lint fixes (`withValues`, `toARGB32`, `WidgetState*`, underscores, braces), global error hooks and generic startup error text in `main.dart`, app version string `1.0.0`.

## F. Deliberately NOT changed (need a decision) — see 12/13
`flutter_local_notifications` 18→23 upgrade; `path_provider_android` override; unused `cupertino_icons`; `material.dart` → `material_ui` migration (27 infos); R8/obfuscation; encryption at rest; `allowBackup`; clipboard-only backup; non-functional Animations/Haptics toggles; missed-habit alert only scheduled for "today"; accessibility labels/touch targets/contrast; launcher label case; package id.

## Update 2026-12-07 (after the audit)
- Added the in-app tutorial and the first-open notification permission prompt.
- Removed the non-functional Animations/Haptics switches.
- Encrypted habit storage with migration; unreadable data is never erased or overwritten, and the Home screen explains it.
- Backup to/from a file; `allowBackup="false"`.
- New packages: `flutter_secure_storage`, `share_plus`, `file_picker`.
- Encryption, `allowBackup`, file backup and the switches are no longer in the 'not changed' list above.

- Fixed: opening or using the app shortly after a reminder's time cancelled the not-yet-delivered alert. Found in a release-build test on the phone.
