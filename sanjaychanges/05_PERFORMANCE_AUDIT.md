# 05 — Performance and FPS Audit

Date: 2026-12-06.

## Measurement status: PARTIALLY MEASURED (emulator only; no physical device)
See "Measured results" at the end. The sections between are the original static analysis. **Original statement, superseded in part:** no FPS, frame-time, jank, memory or startup numbers existed when this was first written. Profiling requires a profile-mode run on a real Android device (or emulator) with Flutter DevTools; none was connected (`flutter doctor` showed only Windows/Chrome/Edge). Everything below is **static analysis of the code** — hypotheses to confirm, not results. Nothing in this document should be read as "FPS is stable".

## How to measure (for the developer, ~30 minutes)
1. Connect a mid-range physical Android phone (ideally 90/120 Hz). `flutter run --profile`.
2. Open DevTools → Performance. Record: scrolling Home with 10+ habits; switching tabs; opening Stats (week/month/year); opening the Add-habit font step; opening the Backup dialog.
3. Record average/P90/P95 frame build+raster times and the janky-frame %; target < 16.6 ms (60 Hz) / < 8.3 ms (120 Hz).
4. Startup: `flutter run --profile --trace-startup`, or `adb shell am start -W com.anushampatel.canopy/.MainActivity` (cold/warm "TotalTime").
5. Repeat with a **large dataset**: restore a backup with ~10 habits × 3 years of daily history (generate JSON with the app's own format).
6. Memory: DevTools Memory tab while switching tabs repeatedly; watch for steady growth.

## Static findings (hypotheses)
| ID | Area | Observation | Expected impact | Action |
|---|---|---|---|---|
| P1 | Streak maths | `Habit.currentStreak`/`bestStreak` walk day by day and call `entryFor`, a linear scan of the history, for every day → O(days × history) per call. They are called in `build()` several times per habit (card, Stats, Streaks incl. inside a sort comparator). | Fine for weeks; likely jank with years of data. | Index history by date (map) once per habit, cache streaks per repository change. **Not changed** (needs profiling first; behaviour-sensitive). |
| P2 | All tabs alive | `MainNavigation` uses `IndexedStack`, so Home/Stats/Streaks/Settings are all built and all watch the repository; every progress tap rebuilds all four. | Wasted work proportional to habit count × history. | Consider lazy tabs or `select`-based rebuilds. Measure first. |
| P3 | Startup | `main` awaits `SettingsService.init()` then `NotificationService.init()` (timezone DB load + plugin init) before the first real screen; a black blank screen is shown meanwhile. `tz.initializeTimeZones()` loads the entire tz database. | Possibly noticeable cold-start delay on low-end phones. | Measure; consider showing UI first and initialising notifications in the background, or `timezone/data/latest_10y.dart`. |
| P4 | Fonts | Previously 8 families were downloaded at runtime (network + first-use jank). Now bundled: no network, but font files are decoded on first use. Font picker renders 8 families at once. | Improved reliability; slight first-open cost of the font step. | Measure the Appearance step. APK grows by ≈8 MB of fonts (see 09 for built size). |
| P5 | Heatmap | Year view now renders 364 cells (was 98), each calling `intensityFor`/`isCompletedOn`/`isScheduledOn` (linear scans) per Stats build, per habit, in a horizontal `SingleChildScrollView` (all cells built eagerly). | Could add cost on Stats with many habits/long history. | Measure; use builder-based layout or precompute the per-day map if janky. |
| P6 | Backup export | JSON is now built only when "Copy" is tapped (was on every dialog build). `jsonEncode` with indentation of a large history runs synchronously on the UI thread. | One-off pause for big data. | Move to an isolate (`compute`) if it exceeds a frame budget in testing. |
| P7 | Restore validation | Debounced (400 ms) instead of per keystroke; parsing still synchronous on the UI thread. | Pause on very large pastes. | `compute` if needed. |
| P8 | Animations | Small `AnimatedContainer`s and one `TweenAnimationBuilder`; no animation controllers, timers or streams to leak. The "Animations" setting is stored but **not read by any widget** (no effect). | Low. | Either wire the setting or remove the toggle (product decision). |
| P9 | Rebuild granularity | `HabitCard` computes streak and subtitles during build; `ActivityStrip` calls `intensityFor` per block. List uses `SliverList.separated` (lazy). | Low for small lists. | — |
| P10 | Release build | No R8/shrinking configured; Flutter's release build is otherwise AOT-compiled. Shader-compilation jank (Impeller on Android) is not expected to be an issue but is unmeasured. | Unknown. | Verify on device in profile mode. |

## Memory / leaks (code review)
No streams, timers, `AnimationController`s, `ScrollController`s or platform subscriptions exist in the app. `TextEditingController`s are disposed (the Settings name dialog now owns and disposes its controller). The settings screen's new listener is removed in `dispose`. No leak was found by reading the code; **not verified with a memory profiler**.

## Before/after comparison
Not possible: no baseline measurements were taken before the changes, and none can be taken retroactively without checking out the original commit on a device.

## Measured results (2026-12-06, emulator — NOT a physical device)
**Setup:** Android Studio emulator `Medium_Phone_API_36.1` (x86_64, Android 16, 1080x2400, software GL via swiftshader, Impeller/OpenGLES), **profile-mode** APK (x86_64 only, 33.4 MB). Seed data (4 sample habits). Flutter VM timeline recorded over ~22 s while scripted `adb input` swiped the Home list up/down 4x and switched Stats/Streaks/Settings/Home tabs. The emulator's `/data` was 94% full and the emulator showed a "System UI isn't responding" dialog, so conditions were poor.

| Metric | Result |
|---|---|
| UI thread, `Animator::BeginFrame` (n=399) | median 1.8 ms, p90 4.8 ms, p99 7.5 ms, max 12.2 ms; 0 frames over 16.6 ms |
| Vsync callback processing (n=399) | median 2.3 ms, p99 8.8 ms |
| Raster thread, `GPURasterizer::Draw` (n=179) | median 46.6 ms, p99 105 ms — **software-rendered emulator GPU; not representative of any phone and not a finding about the app** |
| Cold start (`am start -W` TotalTime) | 8.7 s first launch after install, then 3.1–3.4 s on warm-install relaunches (emulator, profile build) |
| Memory (`dumpsys meminfo`, after the run) | TOTAL PSS ≈ 169 MB (profile build, includes debug/VM service overhead) |
| Errors in logcat | none from the app except the timezone fallback message (fixed, see 11) |

**What this supports:** with 4 habits the Dart/UI work per frame is far below budget; no UI-thread jank was observed. **What it does not support:** any claim about real-device FPS, raster cost, thermal behaviour, 90/120 Hz, or large datasets (10+ habits × years of history — P1/P2/P5 remain unmeasured). Android `gfxinfo` reports 0 frames for Flutter surfaces, so Android's own jank counter was not usable.
**Still required:** the physical-device run described at the top, with a large dataset.
