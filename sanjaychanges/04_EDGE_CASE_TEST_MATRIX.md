# 04 — Edge-Case Test Matrix

Date: 2026-12-06. Scope is limited to what CANOPY actually does: an **offline, local-only habit tracker** (no account, no server, no HTTP). Network scenarios (timeouts, HTTP 4xx/5xx, malformed API JSON, request cancellation) **do not apply** — there are no network calls in app code, and since the fonts are now bundled there is no network use at all.

Status legend: **AUTO** = covered by a passing automated test in this repo · **CODE** = reviewed in code, handled, no test · **DEVICE** = needs a physical Android device (not done) · **OPEN** = known gap · **N/A** = feature does not exist.

## 1. Lifecycle and persistence
| Scenario | Result | Status |
|---|---|---|
| First launch seeds sample habits, history consistent with creation date | Fixed (history now starts at creation) | AUTO |
| Relaunch after deleting all habits does not re-seed | Existing behaviour (`clearAll`/empty list) | AUTO (existing tests) |
| Corrupt stored JSON | Returns no habits, raw text kept under `canopy_habits_v1_unreadable`, no endless spinner | AUTO |
| One damaged habit among good ones | Good habits load, bad skipped, raw copy kept | AUTO |
| Duplicate habit ids in storage | Duplicate skipped | AUTO |
| App backgrounded / killed / restarted | All state is persisted to SharedPreferences on every change; reminders restored by plugin boot receiver | CODE; reminders after reboot **DEVICE** |
| Rotation | Activity handles `configChanges`; layout not tested in landscape | **DEVICE** |
| Low memory / process death | No in-memory-only state except open form drafts (form is lost) | CODE |

## 2. Habit creation / editing
| Scenario | Result | Status |
|---|---|---|
| Empty name / no icon / goal ≤ 0 / goal > 1,000,000 / no day selected / reminders on with no time | Blocked with message | CODE (validation) |
| Very long name / unit / schedule text | Input limited to 80 / 30 / 200 chars; model also clips | AUTO (model) |
| Rapid double-tap "Create Habit" | One habit created (was two) | AUTO (verified failing without fix) |
| Save fails (storage/exception) | Form stays open, message shown, retry works | AUTO |
| Android Back on step 2+ | Goes to previous step instead of discarding the form | CODE |
| Delete dialog text | Real quotation marks (was mojibake) | AUTO |
| Edit keeps history and creation date | Existing behaviour | CODE |

## 3. Logging progress, streaks, stats
| Scenario | Result | Status |
|---|---|---|
| Past-date insert/update/remove, backfilled streak, future/pre-creation rejected | Existing tests | AUTO (existing 9) |
| Day arithmetic across months/years/leap day; no duplicate/skipped day in 400-day walk | Calendar-safe helper | AUTO |
| Streaks across month end; best vs current | Tested | AUTO |
| Daylight-saving transition behaviour | Logic fixed; **not demonstrable on this machine** (India has no DST). Needs a test run in a DST timezone (e.g. CI with `TZ=America/New_York`) or device set to such a zone | **OPEN / DEVICE** |
| Large history (years × many habits) performance | O(days×history) streak maths still in `build()` | **OPEN** (see 05) |
| Count/duration goal clamped to target; rapid +/- taps | Repository clamps; in-memory update is synchronous | CODE |

## 4. Backup / restore / reset
| Scenario | Result | Status |
|---|---|---|
| Valid round trip, missing fields, wrong schema, malformed JSON, failed import leaves data unchanged | Existing tests | AUTO |
| Duplicate ids, >500 habits, >20 MB text | Rejected with message | AUTO |
| Malformed `selectedDays`, `fontWeightIndex: 99`, bad reminder times, over-long text, absurd targets | Sanitised, no crash, re-saves cleanly | AUTO |
| Bad evening check-in time / 500-char name in settings | Ignored / clipped | AUTO |
| Double-tap "Confirm Overwrite" / "Delete All Habits" | Guarded (busy flag) | CODE |
| Typing/pasting a very large backup | Validation debounced 400 ms, not per keystroke | CODE |
| Copy very large backup to clipboard | Failure now shows a message; **no file export exists**, so very large histories (~>1 MB) may not be exportable | **OPEN / DEVICE** |
| Restoring `remindersEnabled: true` without notification permission | Setting is restored; permission is not requested until the user toggles it | **OPEN** (documented limitation) |

## 5. Notifications / Android permissions
| Scenario | Result | Status |
|---|---|---|
| Exact-alarm permission denied/revoked | No longer needed (inexact scheduling); no exception path | CODE; **DEVICE** to confirm reminders arrive |
| Scheduling throws | Isolated per habit; data operations unaffected | CODE |
| POST_NOTIFICATIONS denied (Android 13+) | Toggle explains and does not enable | CODE; **DEVICE** |
| Denied permanently / revoked in Settings, resume after change | Toggle stays on in-app while OS blocks delivery; no re-check on resume | **OPEN** |
| Reminders after reboot / app update | Handled by plugin receivers declared in manifest | **DEVICE** |
| Battery optimisation / Doze | Inexact reminders can arrive minutes late | **DEVICE** |
| Missed-habit evening alert on a day the app is not opened | Scheduled for *today only* when the app runs or data changes; will not fire otherwise | **OPEN** (product decision) |
| Timezone unreadable | Falls back to UTC silently | **OPEN** (low) |

## 6. UI environment
| Scenario | Result | Status |
|---|---|---|
| Small screens / large fonts / overflow | Not systematically tested; see 10 | **DEVICE** |
| Dark / light mode | Dark only by design | N/A |
| Keyboard visibility | Stepper in `Expanded`; `adjustResize` | **DEVICE** |
| Release fonts without internet | Fonts are bundled; asset list/licence/headers verified by test | AUTO; rendering **DEVICE** |

## 7. Not applicable
Login/logout, onboarding, HTTP status handling, retries/cancellation, WebView, deep links, file permissions, location, camera, background services.
