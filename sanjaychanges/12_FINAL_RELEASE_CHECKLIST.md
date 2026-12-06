# 12 — Final Release Checklist

Date: 2026-12-07. Legend: ✅ done and evidenced · 🟡 partly done / needs a check · ⛔ not done (owner named) · ➖ not applicable.
Owner column: **ENG** = engineering (done in this audit), **DEV** = the developer (Anushampatel / sister), **PLAY** = action inside Play Console.

## 1. Build and quality
| # | Item | Status | Owner | Evidence / note |
|---|---|---|---|---|
| 1 | Builds on current SDK (Flutter 3.50.2) | ✅ | ENG | debug, profile, release AAB all built |
| 2 | Unit/widget tests pass | ✅ | ENG | 125 / 125 |
| 3 | Coverage | ✅ | ENG | 76.8 % (notification service weak — device-tested instead) |
| 4 | `flutter analyze` clean of errors/warnings | ✅ | ENG | 27 infos (framework deprecation only) |
| 5 | Release App Bundle produced | ✅ | ENG | `app-release.aab` 54.1 MB, **unsigned** |
| 6 | Release build tested **on a device** | ⛔ | DEV | only profile builds were run on hardware; install the signed AAB via internal testing and re-run section 3 |
| 7 | Dependency CVE scan | ⛔ | DEV | no scanner was run (see 07) |
| 8 | Obsolete javac option warnings traced | ⛔ | DEV | harmless today |

## 2. Signing and identity
| # | Item | Status | Owner |
|---|---|---|---|
| 9 | Create upload keystore (never commit; back it up) | ⛔ | DEV |
| 10 | `android/key.properties` created locally (git-ignored) | ⛔ | DEV |
| 11 | Enrol in **Play App Signing** at first upload | ⛔ | PLAY |
| 12 | Confirm package id `com.anushampatel.canopy` is final (permanent) | ⛔ | DEV |
| 13 | Increase `version:` in pubspec for every upload | ⛔ | DEV |
| 14 | App label `canopy` → `CANOPY`? launcher icon confirmed | 🟡 | DEV |

## 3. Physical-device checks (partly done)
| # | Check | Status | Note |
|---|---|---|---|
| 15 | Cold start, scrolling, tab switching on a real phone | ✅ | OnePlus CPH2613: 0.67–0.88 s; 0 jank frames on UI thread |
| 16 | Fonts render offline | ✅ | seen on phone |
| 17 | Notification permission prompt flow | ✅ | appeared on enabling alerts |
| 18 | Notification delivery (test button) | ✅ | posted, high importance |
| 19 | Evening alert fires at the set time | ✅ | phone: set 01:47, fired 01:48:30 in background (inexact, ~1.5 min late); real 20:30 not yet observed |
| 20 | Habit reminders fire at chosen times | 🟡 | phone: one habit at 02:01 fired ~02:02 in background; several habits/weekdays not tested |
| 21 | Reminders survive reboot and app update | 🟡 | reboot ✅ (alarm restored, app not opened); app update not tested |
| 22 | Behaviour under battery optimisation / Doze (OnePlus is aggressive) | ⛔ | DEV — inexact reminders may be late; consider a note in the listing |
| 23 | Rotation, small phone, large font, split screen | 🟡 | layout tests pass; not run on hardware |
| 24 | TalkBack | ⛔ | DEV (see 10: labels are largely missing) |
| 25 | Large real dataset (1–3 years) on a phone | ⛔ | DEV |
| 26 | Backup → restore round-trip via clipboard | ✅ | phone: copy → paste → valid preview (5 habits, 19 entries); restore not applied |
| 27 | Daylight-saving timezone check | ⛔ | DEV (set device to e.g. America/New_York) |
| 28 | At least one Android ≤ 12 device or emulator | ⛔ | DEV |

## 4. Policy and Play Console (all DEV/PLAY — see 08 and 13)
| # | Item | Status |
|---|---|---|
| 29 | Public **privacy policy** URL | ⛔ |
| 30 | **Data safety** form (expected: no data collected/shared; re-check `allowBackup`) | ⛔ |
| 31 | Content rating questionnaire | ⛔ |
| 32 | Target audience, ads (none), app access (none), health-apps declaration | ⛔ |
| 33 | Store listing: name, short + full description, 512 icon, 1024×500 graphic, ≥ 2 real screenshots | ⛔ |
| 34 | Closed test: **≥ 12 testers × 14 days** if the account is a new personal account | ⛔ |
| 35 | Resolve pre-launch report warnings | ⛔ |

## 5. Product decisions still open
| # | Decision | Default if undecided |
|---|---|---|
| 36 | Encrypt data at rest? (06 S1) | accept + disclose in privacy policy |
| 37 | Keep Android Auto Backup (`allowBackup`)? (06 S2) | keep + disclose |
| 38 | File-based export instead of clipboard? (06 S3) | keep clipboard, warn about size |
| 39 | Animations / Haptics toggles (10 A5) | ✅ | removed from Settings UI (they had no effect); stored values still accepted in old backups |
| 40 | Missed-habit alert is scheduled only for today when the app runs | document, or redesign |
| 41 | Accessibility fixes (labels, 48 dp targets, contrast) (10 A1–A3) | strongly recommended before production |
| 42 | R8/minification and obfuscation (06 S6) | optional |
| 43 | Upgrade `flutter_local_notifications` 18 → 23, drop `cupertino_icons`, explain `path_provider_android` override (07) | schedule after release 1.0 with device testing |
| 44 | Commit the work to Git (nothing committed yet) | DEV to review and commit |

## 6. Go / no-go
- **Internal testing track:** GO once rows 9–11 are done (signing) — engineering is ready.
- **Closed testing:** GO after rows 19–22 and 29–33 are complete.
- **Production:** NO-GO until rows 6, 19–22, 24, 29–35 and the decisions in section 5 are closed.

