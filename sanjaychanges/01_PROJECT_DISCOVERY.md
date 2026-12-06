# 01 — Project Discovery

Audit date: 2026-12-06 · Project: `C:\Users\sanja\canopy_final` · Git: `main`, 1 commit (`1a7fa5f Initial CANOPY Flutter app release`), working tree clean at start.

Status: **Phase 1 complete for configuration and structure. Line-by-line Dart review is Phase 3 and has not started.** Findings marked "(config)" come from reading files; "(measured)" from running a command.

## 1. Application summary
CANOPY is an offline habit/routine tracker: create/edit/delete habits, flexible schedules, completion tracking with past-date logging, streaks, stats and heatmaps, local reminder notifications, customizable icons/colors/fonts, JSON backup/restore. Dark theme only (`themeMode: ThemeMode.dark`).

## 2. Toolchain and versions
| Item | Value | Source |
|---|---|---|
| Flutter on PATH | **3.50.2 (stable), Dart 3.14.2** after approved upgrade (was 3.38.6 / Dart 3.10.7), at `<local Flutter SDK folder>` | measured |
| Second Flutter install | `C:\flutter`, 3.38.3 / Dart 3.10.1 | measured |
| **Project SDK constraint** | `sdk: ^3.12.0` — now satisfied (Dart 3.14.2) | pubspec.yaml |
| Android Gradle Plugin | 8.13.1 | settings.gradle.kts |
| Gradle | 8.14.3 (**below Flutter 3.50.2 minimum 9.3.1**) | gradle-wrapper.properties |
| Kotlin plugin | 2.3.20 declared, **not applied** in app module | settings / app build file |
| Java target | 17 (core library desugaring enabled, desugar_jdk_libs 2.1.4) | app/build.gradle.kts |
| compileSdk / targetSdk / minSdk | `flutter.compileSdkVersion` / `flutter.targetSdkVersion` / `flutter.minSdkVersion` — resolved by the installed Flutter SDK, not pinned | app/build.gradle.kts |
| Application ID / namespace | `com.anushampatel.canopy` | app/build.gradle.kts |
| Version | `1.0.0+1` (pubspec) · `AppConfig.appVersion = '0.1.0'` (mismatch) | pubspec / app_config.dart |
| ABI filter | `arm64-v8a` only | app/build.gradle.kts |
| local.properties | not present in repo (correctly ignored) | measured |

## 3. Architecture (7,402 lines Dart across 33 files)
- **State management:** `provider` (`ChangeNotifierProvider<HabitRepository>` created in `main.dart`).
- **Layers:** `models/habit.dart` (Habit, CompletionEntry, serialization, streak logic) → `services/` (HabitRepository, HabitStorageService, SettingsService, NotificationService, BackupService, sample_data) → `screens/` (MainNavigation, Home, AddHabit [1,506 lines], Stats, Streaks, Settings) → `widgets/` and `theme/`.
- **Navigation:** `MaterialApp` with `MainNavigation` home (bottom-nav style), imperative `Navigator` for sheets/dialogs. No named routes, no deep links.
- **Startup:** `FutureBuilder` over `SettingsService.init()` + `NotificationService.init()`; shows a black blank screen while loading and a plain error screen on failure.
- **Persistence:** `shared_preferences` only (habits and settings, unencrypted, plain JSON).
- **Networking:** none in app code (no `http`, `Uri.parse`, sockets). The only network use is **`google_fonts`, which downloads fonts at runtime** (see §6).
- **Authentication / accounts / backend / analytics / ads / crash reporting / Firebase:** none found.
- **Native code:** `MainActivity : FlutterActivity()` only; no custom platform channels.
- **Debug output:** 6 `print/debugPrint` calls in `lib/` (content to be reviewed in Phase 3/6).

## 4. Dependencies (direct)
`provider`, `shared_preferences`, `google_fonts`, `uuid`, `flutter_local_notifications ^18.0.1`, `timezone`, `flutter_timezone ^5.1.1`, `cupertino_icons` (**no import found in lib/** — likely unused), plus `dependency_overrides: path_provider_android: 2.2.23` (transitive pin; reason undocumented). Full analysis in `07_DEPENDENCY_AUDIT.md` (pending).

## 5. Android manifest (config)
Permissions: `RECEIVE_BOOT_COMPLETED`, `VIBRATE`, `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`. Release manifest has no `INTERNET`; debug/profile manifests do. Activity `exported=true` (launcher only); two notification receivers `exported=false`. `android:label="canopy"` (lowercase). No `allowBackup`/`dataExtractionRules` attribute set (defaults apply). No ProGuard/R8 file; `minifyEnabled`/`shrinkResources` not configured. No `network_security_config`, no FileProvider, no WebView, no deep links.

## 6. Early findings from discovery (to be confirmed/fixed in later phases)
1. **BUILD BLOCKER:** project requires Dart ≥ 3.12; installed SDKs are 3.10.x → `flutter pub get` fails.
2. **BUILD BLOCKER:** Android Gradle script does not compile (see `02_BASELINE_RESULTS.md`).
3. **Release signing config crashes configuration without `key.properties`:** `keystoreProperties["keyAlias"] as String` is evaluated unconditionally, so any build without that file would fail at script evaluation, including debug. (Needs verification once builds run.) Fix must not add credentials — make it conditional.
4. **Release build type has no shrinking/R8 config** (config).
5. **`google_fonts` + no `INTERNET` permission in release:** runtime font downloads cannot succeed in release; fonts silently fall back, and the feature differs between debug and release. Either bundle the font files as assets (preferred, offline app) or declare the permission and disclose it. Also a privacy-disclosure item (fonts requests go to Google).
6. **`SCHEDULE_EXACT_ALARM`:** Play restricts this permission to alarm/calendar-type core functionality and it is denied by default on Android 14+. Need to decide if inexact scheduling suffices. Verified against official policy in Phase 8.
7. **ABI filter `arm64-v8a` only:** excludes 32-bit ARM and x86 devices/emulators; acceptable only as a deliberate choice.
8. Version mismatch `1.0.0+1` vs `AppConfig.appVersion 0.1.0`.
9. `README`/pubspec description is the default "A new Flutter project."; no LICENSE, no privacy policy, no CI config, no store assets in repo.
10. Only 4 test files (27 tests); no screen-level widget tests (`widget_test.dart` is a 15-line smoke test).

## 7. Missing items
Privacy policy, store listing assets, CI/CD, LICENSE, `local.properties` (expected), ProGuard rules, release signing instructions, Firebase config (not needed — none used).
