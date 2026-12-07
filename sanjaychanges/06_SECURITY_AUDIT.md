# 06 — Android Security Audit

Date: 2026-12-06. Method: static review of manifest, Gradle files and all Dart sources; text scans of tracked files. **No dynamic testing, no device, no external scanner.** Release-signing material was inspected only as configuration; no secret values were read or are reproduced here.

## Summary
CANOPY has a small attack surface: no network code, no accounts, no WebView, no deep links, no exported components other than the launcher activity, and now no `INTERNET` permission in release. The main risks are **privacy/data-at-rest** (unencrypted local storage, clipboard backup, auto-backup defaults) and **input handling of restored data** (fixed).

## Permissions (release manifest after changes)
| Permission | Why | Needed? | Notes |
|---|---|---|---|
| `POST_NOTIFICATIONS` | Show reminders (Android 13+, runtime prompt) | Yes | Requested only when the user turns reminders/alerts on. |
| `RECEIVE_BOOT_COMPLETED` | Re-arm scheduled reminders after reboot | Yes | Used by the plugin's boot receiver. |
| `VIBRATE` | Notification vibration | Yes (plugin default) | Normal permission. |
| ~~`SCHEDULE_EXACT_ALARM`~~ | Exact reminder times | **Removed** | Reminders now inexact. Avoids a Play-restricted permission (and the Android 14+ default-deny crash path). |
| `INTERNET` | — | **Not present in release** | Present only in debug/profile manifests (Flutter tooling). Fonts are now bundled, so release needs no network. |

## Findings
| ID | Severity | Finding | Status |
|---|---|---|---|
| S1 | **MEDIUM** | **Unencrypted personal data at rest.** Habits/history/name are plain JSON in SharedPreferences (app-private storage, but included in device backups and readable on rooted devices). Habit names and history can imply health or religious/lifestyle information. | **OPEN – decision.** Options: accept (document in privacy policy) or move to encrypted storage (Android Keystore-backed, e.g. `flutter_secure_storage` for a key + encrypted store). Not changed: new dependency / product decision. |
| S2 | **MEDIUM** | **Auto Backup defaults.** `android:allowBackup` is not set (defaults to true): app data can be copied to the user's Google Drive backup and restored to another device. No `dataExtractionRules`/`fullBackupContent` configured. | **OPEN – decision.** Either keep (then say so in privacy policy/Data safety) or set `allowBackup=false` / add extraction rules. |
| S3 | **MEDIUM** | **Backup/restore via clipboard.** The full export (names, history, preferences) is placed on the system clipboard, readable by other apps/keyboards on some Android versions and by clipboard managers. Restore pastes arbitrary text. | Mitigated: failure handling, size limits, strict validation. **OPEN:** consider a file-based export through the system file picker instead of the clipboard. |
| S4 | **HIGH → FIXED** | **Untrusted restore input could crash or brick the app** (malformed lists, out-of-range font index, duplicate ids, giant strings). | **Fixed and unit-tested** (see 11). Limits: 20 MB, 500 habits, 80/30/200-char text. |
| S5 | LOW | `debugPrint` writes habit names to logcat in a failure path (`notification_service.dart`, "Could not schedule reminders for …"). `debugPrint` is not stripped in release. | **OPEN (low).** Log the habit id instead. |
| S6 | LOW | No release-mode code shrinking/obfuscation is configured (no R8 rules, no `--obfuscate`). Not a secret-leak issue (no secrets in code) but increases reverse-engineering ease. | **OPEN.** Decide on R8/shrinking; test release build. |
| S7 | LOW | Release signing: `android/app/build.gradle.kts` reads `android/key.properties` (git-ignored) **only if the file exists** (changed from crashing). With no file, release is unsigned. Property *names* only are referenced; no credentials are in the repo. | OK; production signing is the developer's task (see 13). |
| S8 | INFO | Network security: no HTTP/HTTPS calls, no `usesCleartextTraffic`, no custom trust manager, no certificate pinning needed. | OK |
| S9 | INFO | Components: `MainActivity` exported (launcher intent filter, required). Notification receivers `exported=false`. No services, providers, WebView, JS bridges, deep links, PendingIntent code in app sources. | OK |
| S10 | INFO | Secrets scan of tracked files: no API keys, tokens, Firebase config, keystores or `key.properties` tracked. The only keyword hit is the signing block's property *names*. `.gitignore` excludes `*.jks`, `*.keystore`, `key.properties`, `local.properties`. | OK |
| S11 | INFO | App stores no credentials/session tokens (no accounts). | N/A |
| S12 | INFO | No crash-reporting/analytics SDK: unhandled errors are logged locally only (new global handlers). | OK; also means field crashes are invisible except via Play Console vitals. |

## Dependency vulnerabilities
Not scanned — see `07_DEPENDENCY_AUDIT.md`. `flutter_local_notifications` is five major versions behind; review its changelog for security-relevant fixes before release.

## What was not tested
Rooted-device access, backup extraction (`adb backup`/Drive restore), clipboard exposure on specific Android versions, release-build behaviour, and any dynamic analysis.

## Update 2026-12-07 (after the audit)
- **S1 resolved:** habits and history are encrypted at rest (`flutter_secure_storage` 11.2, `resetOnError: false`). Settings, including the display name, remain in plain SharedPreferences. If an encrypted write fails the app falls back to plain storage so nothing is lost. Unreadable encrypted data is not overwritten except by an explicit restore.
- **S2 resolved:** `android:allowBackup="false"`. Device-to-device transfer behaviour was not tested.
- **S3 reduced:** backup can be shared as a file and restored through the system file picker (no storage permission). The clipboard option remains.
- A shared backup file is **not encrypted**.
