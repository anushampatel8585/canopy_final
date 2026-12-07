# 07 — Dependency Audit

Date: 2026-12-06 · Flutter 3.50.2 / Dart 3.14.2. Method: `pubspec.yaml`/`pubspec.lock`, imports in `lib/`, `flutter pub outdated`. **No vulnerability database was queried** (no network scan tool was run); "known vulnerabilities" below means none were found by inspection and none are reported by `pub`, not that none exist — run `flutter pub outdated` / a scanner of the developer's choice (e.g. OSV) before release.

## Direct dependencies
| Package | Version | Used? | Purpose | Android permissions / native | Notes |
|---|---|---|---|---|---|
| provider | 6.1.x | yes (8 imports) | state management | none | Maintained, stable. |
| shared_preferences | 2.5.5 (2.5.6 available) | yes | local habits + settings | none | Data stored **unencrypted** (see 06). Patch update available, safe. |
| uuid | 4.5.x | yes | habit ids | none | Fine. |
| flutter_local_notifications | 18.0.1 (latest 23.0.4) | yes | reminders | Needs `RECEIVE_BOOT_COMPLETED`, `POST_NOTIFICATIONS`, `VIBRATE` (declared) | **5 major versions behind.** Works with the pinned API (`uiLocalNotificationDateInterpretation`, etc.). Upgrading changes the API and needs desugaring/AGP checks; **not done** — recommend a planned upgrade with device testing. `SCHEDULE_EXACT_ALARM` is no longer required by this app. |
| timezone | 0.9.4 (0.11.2) | yes | zoned scheduling | none | Loads the full tz database at startup (startup cost — see 05). Update optional. |
| flutter_timezone | 5.1.1 | yes | device timezone id | none | OK. |
| cupertino_icons | 1.0.9 | **no import in lib/** | — | — | Unused; harmless font asset in the bundle. Can be removed in a follow-up (left in place: not part of the approved scope). |
| ~~google_fonts~~ | removed | — | was runtime font download | needed INTERNET | **Removed** in this audit; replaced by 8 bundled OFL fonts. The app no longer contacts any server. |

## Overrides
`dependency_overrides: path_provider_android: 2.2.23` — origin undocumented. `pub deps` shows `path_provider*` is **still in the dependency tree** after removing `google_fonts` (via another package), so the override is not obviously dead. Ask the original developer why it was added (a past build/Windows-lock problem?) and test removing it; **not changed**.

## Transitive / toolchain
- `pub get` on Flutter 3.50 raised several transitive packages within existing constraints (meta, matcher, test_api, vector_math, …) — see `git diff pubspec.lock`. No major jumps were forced.
- Build warning from the debug build: javac `[options] source/target value 8 is obsolete` — originates in a plugin/module build, not in app sources. Not yet traced to a specific plugin.
- Toolchain changes made for Flutter 3.50.2: Gradle 9.5.0, AGP 9.3.1, Kotlin plugin 2.4.20 (matches a fresh Flutter 3.50.2 template).

## Recommendations
1. Find out why the `path_provider_android` override exists; try removing it and building.
2. Remove `cupertino_icons` if no Cupertino icons are wanted.
3. Plan a separate, tested upgrade of `flutter_local_notifications` (18 → 23) and `timezone`.
4. Pin the Flutter SDK version the team builds with (e.g. a `.fvmrc` or documented version) — the project already requires Dart ≥ 3.12, i.e. a recent Flutter.
5. Scan dependencies for known CVEs with the team's preferred tool before release.

## Update 2026-12-07 (after the audit)
Added: `flutter_secure_storage` (encryption at rest), `share_plus` (share backup file), `file_picker` (choose backup file). Exact versions are in `pubspec.lock`. No CVE database was queried for them.
