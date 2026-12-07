# WHAT TO DO NEXT - CANOPY

Start here. You received the branch `audit-hardening-and-whattodonext`. Follow the steps in order.

**Nothing here is signed or published. No signing key or password was created for you, and nobody has touched your Play Console.**

---

## Step 1 - Get the branch
In a terminal, inside your project folder. Commit or stash your own unsaved changes first.

```
git fetch origin
git switch audit-hardening-and-whattodonext
```

No local copy yet? Run `git clone https://github.com/anushampatel8585/canopy_final.git`, go into the folder, then run the `git switch` line.

## Step 2 - Check it works on your computer
You need Flutter **3.50.2 stable** (or newer) and Android SDK 36.

```
flutter pub get
flutter analyze
flutter test
```

Expect: no errors or warnings (about 30 "info" notices are fine) and **all 141 tests pass**.

Then plug in your phone, run `flutter run --profile` and try the app.

## Step 3 - Review the changes before merging
Nobody else has reviewed them. `git diff main...HEAD -w` hides formatting noise. Look hardest at:
- `lib/services/habit_storage_service.dart` (habits are now encrypted)
- `lib/services/notification_service.dart` (reminders)
- `android/app/src/main/AndroidManifest.xml`

Decide these. They are yours to change:
- **Android Auto Backup is OFF.** Habits do not follow a user to a new phone unless they save a backup file.
- **Three new packages:** `flutter_secure_storage`, `share_plus`, `file_picker`.
- **Package id** `com.anushampatel.canopy`. It can never change after the first upload.
- **App name on the phone** shows as `canopy`. Change it to `CANOPY` if you want.

## Step 4 - Merge into main
When you are happy, open a pull request from this branch to `main` on GitHub and merge it.

## Step 5 - Create your signing key (only you)
```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
- Choose your own passwords. Back up the `.jks` file and passwords somewhere safe.
- Create `android/key.properties` containing `storePassword`, `keyPassword`, `keyAlias` and `storeFile`.
- **Never commit or share these.** `key.properties` is already ignored by git. Keep the `.jks` file outside the project folder.

## Step 6 - Build the app for Google Play
```
flutter build appbundle --release
```
Output: `build/app/outputs/bundle/release/app-release.aab`

## Step 7 - Set up the app in Play Console
- Create your developer account, then **Create app**.
- **Privacy policy:** a public web page. It can truthfully say: habits are stored only on the phone (encrypted); no account, ads, analytics or internet access; a backup leaves the app only when the user copies or shares it, and that file is not encrypted; reminders are optional.
- **App content:** Data safety (expected: no data collected or shared), content rating, target audience (not children), ads = none, health apps declaration (habit tracker, not medical).
- **Store listing:** descriptions, 512x512 icon, 1024x500 feature graphic, at least 2 phone screenshots. No health claims.

## Step 8 - Internal testing
Upload the `.aab` to **Testing > Internal testing**, accept **Play App Signing**, add yourself as a tester and install from the Play link. On that installed app check:
- a habit reminder and the evening alert arrive with the app closed
- they still arrive after restarting the phone, and after leaving it overnight
- backup to a file, then restore it

## Step 9 - Closed testing
New personal developer accounts need **at least 12 testers opted in for 14 days** before production. Start early. Fix what the pre-launch report finds.

## Step 10 - Release
Apply for production access, then release (a staged rollout such as 20% is safer). Watch **Android vitals** for crashes, because the app has no crash reporter of its own.

---

## What was changed
- Builds with current tools (Flutter 3.50.2, Gradle 9.5, AGP 9.3.1, Kotlin 2.4.20). No internet permission; fonts are bundled.
- Fixed: crashes from bad or restored data, reminders 5.5 hours off on some Indian phones, very slow screens with years of history, wrong date after midnight, duplicate habits from fast taps, daylight-saving date maths, layout overflows, reminders lost when the app was used just after their time.
- Added: in-app tutorial, notification permission request, encrypted habit storage, backup to a file.
- Removed: the Animations and Haptic feedback switches (they did nothing).

## What was tested on a real phone (OnePlus, Android 16)
- **Test builds:** tutorial, creating and logging habits, statistics screens, reminders in the background, after a reboot and after an app update, "Don't allow" notifications, encryption, backup and restore (by hand).
- **Release build** (signed with the Android debug key, for testing only): opens with existing data, test notification, evening alert, a habit reminder.

## Not tested
Other phone brands, Android 12 or older, daylight-saving time zones, battery saver or a long idle phone, large amounts of data on a phone, screen readers, and the build signed with your key and installed from Play.

## Known gaps (fix when you can)
- Screen-reader labels are missing and some buttons are small.
- Reminders can be a few minutes late. Keep them that way: do **not** add `SCHEDULE_EXACT_ALARM`, `USE_EXACT_ALARM` or `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, which Google Play restricts.
- Later: upgrade `flutter_local_notifications` (18 to 23) and test reminders again.

More detail is in the reports in `sanjaychanges/` (01-14).
