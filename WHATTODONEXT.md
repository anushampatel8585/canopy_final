# WHATTODONEXT - CANOPY: what was done and what you do next

Date: 2026-12-07. Read this first. Details live in `sanjaychanges/` (reports 01-14).
**No signing key, password or Play Console action was created or done by anyone but you. Nothing in this branch is signed or published.**

## 1. What was done (summary)
- Upgraded to Flutter 3.50.2 / Gradle 9.5.0 / AGP 9.3.1 / Kotlin 2.4.20 so the app builds today.
- Release app needs **no INTERNET permission**; fonts are bundled (no runtime download).
- Reminders now use **inexact alarms** (no SCHEDULE_EXACT_ALARM, which Play restricts).
- Fixed: crashes from corrupt/restored data, reminders 5.5 h off on `Asia/Calcutta` phones, 163 s freeze with 3 years of history (about 85x faster), stale date after midnight, double-create on fast taps, DST-unsafe day maths, layout overflows on small phones/large fonts.
- Added: in-app **How to use CANOPY** tutorial (first launch, replay in Settings > General); notification permission is asked on first open (and again when a reminder is switched on if still denied).
- Removed: the **Animations** and **Haptic feedback** switches (they did nothing).
- **Encryption at rest:** habits are now stored encrypted (`flutter_secure_storage`, key in Android Keystore). Old plain data moves over on first launch. If encrypted data cannot be read, the app says the habits couldn't be opened (with **Try again**), does not overwrite them and blocks backing up an empty list; restoring a backup replaces them.
- **Backup to a file:** Backup has **Share** (save/send a `.json` file) and Restore has **Choose** (pick a file); the clipboard still works.
- **Android Auto Backup is now off** (`allowBackup="false"`).
- New packages: `flutter_secure_storage`, `share_plus`, `file_picker`.
- Tests: **141 automated tests pass** (was about 19). `flutter analyze`: 0 errors, 0 warnings (about 29 deprecation infos).
- Release App Bundle builds (about 54 MB, **unsigned**).

## 2. Tested on a real phone (OnePlus, Android 16)
Cold start 0.7-0.9 s; smooth scrolling; tutorial; create habit (all steps); logging; data survives restart; Stats week/month/year; Edit Log; Streaks; Backup copy -> Restore preview; notification permission prompt; test notification; **evening check-in alert fired with the app in the background** (set 01:47, delivered 01:48:30); a **habit reminder fired in the background** (set 02:01, delivered about 02:02); the first-open notification permission prompt appears on a fresh install; after a **phone reboot** the reminder alarm was restored without opening the app (about 2.5 min after boot); the alarm also survived an **app update**; after **Don't allow** the app keeps running and switching a reminder on asks again, and after a second Don't allow the app tells the user to enable notifications in device settings; with the final storage code, habits are encrypted and a logged change survives a full restart; stored habits were unreadable text on the device after migration; the share sheet and file picker open; saving a backup file and restoring from it works (done by hand by the tester). Inexact alarms can be a few minutes late. These were debuggable profile builds. A **release build** (signed with the Android debug key only, for testing) also opened with existing data, showed the test notification, and delivered the evening alert even though the app was opened and used just after the due time (a bug fixed on 2026-12-07 used to drop it). Habit reminders have the same fix but it is covered by automated tests only.

## 3. NOT tested - please test
The real 20:30 alert and many habits/weekdays; a real encryption-key failure (covered by an automated test only); battery optimisation/Doze (OnePlus/Xiaomi/Samsung may delay); TalkBack (icon grid has no labels); DST timezone; Android 12 or older; large real dataset; the **signed release build** from Play.

## 4. Do this, in order (on your own computer)
1. `flutter pub get`, `flutter analyze`, `flutter test` (expect 141 pass). Review the diff (`git diff -w`).
2. **Create the upload key** yourself (never share/commit it): see `sanjaychanges/13_HANDOVER_TO_DEVELOPER.md` section 6. Make `android/key.properties` (git-ignored).
3. `flutter build appbundle --release` -> upload to **Play Console > Internal testing**; install from Play and repeat section 3 above.
4. Decide open questions in `sanjaychanges/12_FINAL_RELEASE_CHECKLIST.md` section 5. Check you are happy with **Auto Backup off** (habits do not follow the user to a new phone unless they save a backup file) and the three new packages. Also: accessibility labels/48 dp targets, launcher label `CANOPY`, confirm package id `com.anushampatel.canopy` - permanent.
5. Play Console: **privacy policy** URL, **Data safety** (expected: no data collected), content rating, target audience, ads = none, health-apps declaration, store listing (512 icon, 1024x500 graphic, 2+ screenshots).
6. **Closed testing**: at least **12 testers for 14 days** (required for new personal accounts), fix pre-launch report issues.
7. Apply for production, then roll out (staged, e.g. 20%).
8. Later: upgrade `flutter_local_notifications` 18 -> 23, remove `cupertino_icons`, consider R8.

## 5. Notification notes for the privacy policy / listing
Keep reminders **inexact**. Do not add `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM` or `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`: Google Play restricts them and a habit tracker does not need them. If a phone delays alerts, the user can set the app's battery use to unrestricted in Android settings.

Reminders are optional and local; the user can turn them off in the app or Android settings. Alarms are inexact (may be a few minutes late). The app sends nothing anywhere by itself; a backup leaves the app only when the user copies or shares it.
