# 14 — Executive Summary

Date: 2026-12-07 · App: CANOPY 1.0.0 (offline habit tracker, Flutter) · Scope: engineering audit, QA, security, performance and Google Play readiness.

## Final status: **READY FOR INTERNAL TESTING**
Engineering work is done to the point where a signed build can be given to testers. **It is not production-ready.** Production is **blocked by developer and Play Console actions** (signing, privacy policy, Data safety, listing, the 12-tester/14-day closed test) and by real-device checks that were not possible here (reminder firing at the set time, reboot/update, battery optimisation, TalkBack). "It builds" was never treated as "it is ready".

## What was verified, and how
| Area | Result | Evidence |
|---|---|---|
| Automated tests | 125 pass; 76.8 % coverage measured at 113 tests (not re-measured); was ≈ 19 tests / 48 % | `flutter test --coverage` |
| Static analysis | 0 errors, 0 warnings, 27 infos (framework deprecation) | `flutter analyze` |
| Builds | debug, profile, **release AAB 54.1 MB (unsigned)** | real builds |
| Real phone (OnePlus, Android 16, 120 Hz) | cold start 0.67–0.88 s; 389 frames, 0 UI-thread frames over 16.6 ms, raster p99 7.2 ms; notification prompt, test notification delivered; evening alert registered for 20:30 IST | adb + Flutter timeline |
| Phone E2E (2026-12-07, profile build) | tutorial, new habit (all 6 steps), logging, persistence after relaunch, Stats week/month/year, Edit Log sheet, Streaks, Backup copy → Restore preview (5 habits / 19 entries valid), tutorial replay; no crashes in log | adb + uiautomator |
| Notifications (phone) | evening alert and habit reminder fired in background; alarm restored after reboot; permission prompt on first open | adb dumpsys |
| Not verified | real 20:30 firing, app-update persistence, Doze/battery, DST, TalkBack, large data on hardware, Android ≤ 12, release-signed build | see 09 / 12 |

## Findings by severity
| Severity | Count | Items (status) |
|---|---|---|
| **CRITICAL** | 0 | — |
| **HIGH** | 5 | Corrupt/hostile data could crash or brick the app (**fixed**); reminders crashed on Android 14+ without exact-alarm permission (**fixed**); **reminders 5.5 h off on `Asia/Calcutta` phones** (**fixed**); **163 s freeze potential with 3 years of history** (**fixed, ≈ 85× faster**); runtime font download needed INTERNET and failed offline (**fixed, fonts bundled**) |
| **MEDIUM** | 9 | Stale date/greeting after midnight (**fixed**); double-create on rapid taps (**fixed**); DST-unsafe day maths (**fixed in code, unverified in a DST zone**); layout overflows on small phones / large fonts (**fixed**); unencrypted data at rest (**open decision**); Auto Backup enabled by default (**open decision**); clipboard-only backup (**open**); missing screen-reader labels (**open**); touch targets < 48 dp (**open**) |
| **LOW** | 8 | `debugPrint` of habit name; no R8/obfuscation; contrast of tertiary text; non-functional Animations/Haptics switches; missed-habit alert only scheduled for today; launcher label lower-case; unused `cupertino_icons`; unexplained `path_provider_android` override |
| **INFO** | several | notifications plugin 5 majors behind; javac "source 8" warnings; no crash reporter by design; dark theme only; English only |

## Changes made vs. not made
Made (details in 11): toolchain upgrade (approved), data hardening, inexact reminders, timezone alias fix, performance index, midnight/resume refresh, bundled fonts, layout fixes, 100 new tests. **Not made** (need decisions): encryption, backup design, accessibility work, plugin major upgrade, Animations/Haptics toggles, R8.

## Risks the owner should accept or close
1. Reminders are **inexact** (Android may delay them by minutes; the phone showed a 1-hour window) and OnePlus-class phones may kill alarms under battery restrictions — verify and tell users.
2. No crash reporting — field problems appear only in Play Console vitals.
3. Data is plain text on the device and may be included in Google backups unless the developer decides otherwise.
4. All work is **uncommitted** in the working tree; reformatting makes the diff large.

## Honest limits of this audit
Single phone and one Android version; profile (not release) builds on hardware; 4-habit sample dataset on the phone; no external security scanner or CVE database was queried; no TalkBack session; Play policy statements were checked against Google Play Console Help on 2026-12-06 and can change.

## Next three actions
1. DEV: create the upload key, build the signed AAB, upload to **Internal testing** and run the checklist in 12 on that build.
2. DEV: decide the open product questions (12 §5) and fix accessibility basics (10 A1–A3).
3. PLAY: privacy policy, Data safety, content rating, listing, then start the 12-tester / 14-day closed test.

