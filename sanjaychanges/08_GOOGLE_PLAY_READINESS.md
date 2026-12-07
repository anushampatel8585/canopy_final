# 08 — Google Play Readiness

Date: 2026-12-07. Evidence labels: **AUTO** (automated test/build), **CODE** (read in source), **DEVICE** (observed on emulator/phone), **OPEN** (needs the developer or Play Console), **N/A**.

**Honest scope:** this document states what the *app* satisfies and what *must still be done in Play Console by the developer*. Nothing here means "approved by Google". Nothing was uploaded, signed with a production key, or submitted.

## 1. Technical requirements
| Requirement | Status | Evidence |
|---|---|---|
| Target API level 36 (required for new apps/updates as of the verification date) | Met | Built manifest: targetSdk 36, compileSdk 36, minSdk 24 (AUTO, debug build inspected) |
| Android App Bundle (.aab) for upload | Builds unsigned | See 02/09 for the bundle build result |
| Release signing | **OPEN** — developer | `android/app/build.gradle.kts` signs only when `android/key.properties` exists; no key was created by this audit |
| Play App Signing | **OPEN** — developer | Enrol in Play Console on first upload (see 13) |
| 64-bit support | Met | arm64-v8a and x86_64 libraries present (CODE/AUTO) |
| `versionCode`/`versionName` | 1 / 1.0.0 | pubspec `version`; must increase on every upload |
| Package name | `com.anushampatel.canopy` | Permanent once published — confirm with the developer it is the intended id |
| Launcher label | `canopy` (lower-case) in `AndroidManifest.xml` | **Recommend** `CANOPY`; cosmetic, not changed (branding decision) |

## 2. Permissions (release manifest)
`POST_NOTIFICATIONS` (runtime, asked only when reminders are enabled), `RECEIVE_BOOT_COMPLETED`, `VIBRATE`. **No `INTERNET`, no exact-alarm, no storage, location, contacts, camera or microphone permissions** (CODE; INTERNET exists only in debug/profile manifests added by Flutter tooling). No permission declaration forms are expected for this set. (OPEN: confirm in Play Console's pre-launch/App content pages.)

## 3. Policy items the developer must complete in Play Console (OPEN)
| Item | What the app does / suggested answer | Notes |
|---|---|---|
| **Privacy policy URL** | Required. The app collects no data off-device. Policy should say: habit data, name and settings are stored locally; no accounts, analytics, ads or network use; backups go to the user's clipboard on request; Android Auto Backup may copy app data to the user's Google account unless disabled (see 06 S2). | Policy must be hosted at a public URL. Template points are in 13. |
| **Data safety form** | "No data collected", "no data shared" is consistent with the code (no network, no SDK). **Re-verify if `allowBackup` stays on** and after any dependency change. | Form answers are the developer's legal responsibility. |
| **Content rating (IARC)** | Questionnaire: no violence/sexual content/gambling/user-generated sharing. Expect "Everyone"-type rating. | Developer submits it. |
| **Target audience** | Adults/general audience; not designed for children. Do not select under-13 unless the developer intends Families policy compliance. | |
| **Ads declaration** | No ads. | |
| **App access** | No login; all features open. | |
| **Health apps declaration** | Habit tracker with free-form habit names (e.g. hydration). Not medical; does not diagnose. Complete the declaration honestly; do not make medical claims in the listing. | Read the current Health apps form wording. |
| **Account deletion** | N/A — no accounts. | |
| **News/financial/government** | N/A. | |

## 4. Store listing assets (OPEN — not in repo)
App name, short description (≤80 chars), full description (≤4000), 512×512 icon, 1024×500 feature graphic, ≥2 phone screenshots (use real-device captures), category. Launcher icon exists in `mipmap` (default Flutter icon should be checked/replaced by the developer — see 10).

## 5. Testing track requirements (OPEN)
For a **new personal developer account**, Play requires a **closed test with at least 12 testers opted in for 14 continuous days** before production access can be requested (verified 2026-12-06 against Play Console Help). Organisation accounts may be exempt. The developer must check which applies to their account.

## 6. Policy-sensitive behaviours reviewed
| Topic | Finding |
|---|---|
| Notifications | Reminders are user-initiated and configurable; no marketing notifications. Inexact scheduling means reminders can arrive minutes late (documented to users in 13). |
| Background execution | None beyond notification delivery by the OS; no services, no foreground service. |
| Deceptive behaviour / permissions | None found. |
| User data / clipboard | Export puts full habit data on the clipboard only when the user taps Copy (CODE). Mention in privacy policy. |
| Third-party SDKs | None with network or tracking behaviour (07). |
| Open-source licences | Bundled fonts are SIL OFL 1.1; licence texts are shipped and shown in Settings → licences (AUTO test). |

## 7. Pre-launch checklist verdict
Engineering side: ready for **internal testing**. Not ready for production until the OPEN items above are done by the developer and a real-device pass (09) is complete.

## Update 2026-12-07 (after the audit)
Where the text above mentions Auto Backup or clipboard-only backup, this replaces it: Auto Backup is **off**, and a backup leaves the app only when the user copies it or shares the file. The privacy policy should say so. Re-check the Data safety answers against the three new packages.
