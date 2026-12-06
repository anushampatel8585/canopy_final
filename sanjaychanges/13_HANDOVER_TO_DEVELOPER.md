# 13 — Handover Guide for the Developer

Audience: the person who will sign and publish CANOPY (the original developer). Written step by step. **Contains no secrets and none were created.** Steps are labelled **[ENG]** (already done in this repo), **[DEV]** (you, on your computer) and **[PLAY]** (you, inside Play Console).

## 1. What was done (summary)
- Moved the project to Flutter 3.50.2 (Gradle 9.5.0 / AGP 9.3.1 / Kotlin 2.4.20) so it builds today. **[ENG]**
- Removed the exact-alarm permission and the runtime font download; the release app needs **no INTERNET**. **[ENG]**
- Fixed data-loss/crash risks from bad stored or restored data, a 5.5-hour reminder error on Indian phones (`Asia/Calcutta`), a stale date after midnight, a multi-minute slowdown with years of history, double-submit bugs and three layout overflows. **[ENG]**
- 125 automated tests (76.8 % coverage at 113 tests), an in-app "How to use CANOPY" tutorial (shown once, replayable in Settings), plus checks on a real OnePlus phone (startup 0.7–0.9 s, smooth scrolling, notification permission, test notification delivered, evening alert registered for 20:30). **[ENG]**
- All reports are in `sanjaychanges/`. Full change list: `11_FIXES_AND_CHANGELOG.md`.

## 2. First: set up and verify your machine [DEV]
1. Install Flutter **3.50.2 stable** (or newer) and Android Studio with Android SDK 36.
2. Open a terminal in the project and run:
   ```
   flutter pub get
   flutter analyze
   flutter test
   ```
   Expect: no errors, **125 tests pass**, ~27 info notices (deprecations, safe).
3. Read `git status`. Nothing is committed. Review the changes (`git diff -w` hides formatting noise), then commit them in sensible pieces.

## 3. Physical-device tests you must do [DEV]
Use a real phone with a **profile** build first: `flutter run --profile`.
1. Turn on **Habit reminders**, allow notifications, create a habit with a reminder 3 minutes ahead; confirm it arrives (inexact — may be a few minutes late).
2. Turn on **Missed habit alerts**; set the check-in time 3 minutes ahead; leave one habit incomplete; confirm the alert.
3. Restart the phone; confirm reminders still arrive. Update the app (install a higher versionCode) and re-check.
4. Phone **settings → battery → CANOPY → unrestricted**, and compare with the default; OnePlus/Xiaomi/Samsung may delay or drop alarms.
5. Add 1–3 years of history (restore a backup you generate) and scroll Home/Stats; it should stay smooth.
6. Change the phone to a **daylight-saving timezone** (e.g. America/New_York) around a DST date and check streaks and reminder times.
7. Turn on TalkBack and try to log a habit (expect poor labels — see `10_UI_ACCESSIBILITY_AUDIT.md`).
8. Try font size at maximum and a small phone; rotate.

## 4. Decisions to make before release [DEV]
Answer each in `12_FINAL_RELEASE_CHECKLIST.md` section 5. Most important: encrypted storage or not; keep Android Auto Backup or not; the non-working **Animations/Haptics** switches (remove or wire up); accessibility fixes; launcher label `CANOPY`; confirm package id `com.anushampatel.canopy` (permanent).

## 5. Privacy policy [DEV]
You must host a public web page and link it in Play Console. It should truthfully say (adapt to your decisions):
- CANOPY stores habit names, schedules, progress and the user's display name **only on the device**.
- No account, no analytics, no ads, no network access, no data sent to the developer or third parties.
- Backups are created only when the user taps Copy and go to the clipboard; the user is responsible for where they paste it.
- If Android Auto Backup stays enabled, Android may back up app data to the user's Google account under Google's terms.
- Reminders use notifications that the user can turn off in the app or in Android settings.
- Contact email for questions; how a user deletes data (uninstall or "Reset all habit data").

## 6. Signing — do this yourself, never share the files [DEV]
1. Create an **upload key** (only you hold it):
   ```
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
   Choose your own passwords. **Back up the .jks and passwords in a password manager.** Never commit them, never paste them in chat or tickets.
2. Create `android/key.properties` (already git-ignored) with `storePassword`, `keyPassword`, `keyAlias`, `storeFile` pointing to your file. The build script uses it only if it exists.
3. Build: `flutter build appbundle --release`. Output: `build/app/outputs/bundle/release/app-release.aab`.
4. In Play Console, accept **Play App Signing** on the first upload — Google keeps the app-signing key; you keep the upload key.

## 7. Play Console, in order [PLAY]
1. Create the app (name, language, app/game, free).
2. **App content**: privacy policy URL, ads = none, app access = all functionality available without login, content rating questionnaire, target audience (not children), **Data safety** (no data collected/shared, if the privacy policy matches), health apps declaration (habit tracker, not medical).
3. **Store listing**: descriptions, 512×512 icon, 1024×500 feature graphic, ≥ 2 real phone screenshots; avoid health claims.
4. **Testing → Internal testing** → create release → upload the signed `.aab` → add yourself as tester → install from the Play link. Re-run section 3 on this Play-delivered build.
5. **Closed testing** (required for new personal accounts): add **at least 12 testers**, keep them opted in **14 days**, collect feedback.
6. Read the **pre-launch report** and fix crashes/accessibility flags it lists.
7. Apply for **production access**, then create the production release and roll out (consider a staged rollout, e.g. 20 %).

## 8. After release
Watch Play Console **Android vitals** (crashes, ANRs) — the app contains no crash reporter, so this is your only field signal. Plan the dependency upgrades from `07_DEPENDENCY_AUDIT.md` (notifications plugin 18 → 23) with device testing.

## 9. Where to look
`01` discovery · `02` baseline · `03` code quality · `04` edge cases · `05` performance · `06` security · `07` dependencies · `08` Play readiness · `09` testing · `10` UI/accessibility · `11` changelog · `12` checklist · `14` executive summary.

