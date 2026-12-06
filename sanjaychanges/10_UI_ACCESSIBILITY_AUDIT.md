# 10 — UI, UX and Accessibility Audit

Date: 2026-12-07. Method: code review, widget tests at several screen sizes/text scales (AUTO), and screenshots on an Android 16 emulator (DEVICE). **No screen-reader (TalkBack) session and no physical-device visual review has been done yet.** Design, layout and behaviour were preserved; only overflow fixes were made.

## Verified by automated/visual checks
| Check | Result | Evidence |
|---|---|---|
| Bundled fonts render (no network) | 8 families render; Space Grotesk and the serif face seen on screen | DEVICE screenshot; AUTO font tests |
| Layout on 360×640 dp at text scale 1.0 / 1.5 / 2.0, all four tabs | Pass after fixes | AUTO `small_screen_test` |
| Home at 2× text on a normal phone | Pass after fix | AUTO `app_flows_test` |
| Stats/Streaks with 0, 1 and 6 habits × 3 years of data | Render without errors | AUTO |
| Date/greeting after midnight or resume | Fixed (was stale) | AUTO `day_change_test`; DEVICE (Mon Dec 7 shown correctly) |

## Layout defects found and fixed
| ID | Defect | Fix |
|---|---|---|
| U1 | Stats card header: habit name + streak text in a `Row` overflowed on 360 dp phones (3 px at normal text, 284 px at 2×); a long name (limit 80 chars) overflows at any size | Name `Expanded` with ellipsis; streak `Flexible` (stats_screen.dart) |
| U2 | Home "Your Habits" row overflowed by 40 px at 2× text | Title `Expanded` + ellipsis (home_screen.dart) |
| U3 | Home date/greeting stale after midnight | Midnight timer + resume refresh |

## Open findings (not changed — need a design decision or device review)
| ID | Severity | Finding | Recommendation |
|---|---|---|---|
| A1 | MEDIUM | **Screen-reader labels almost absent.** Only 2 `Semantics`/`tooltip` uses in `lib/`. The round +/−/check buttons, heatmap cells and activity strip have no accessible names, so TalkBack announces nothing useful. | Add `Semantics(label: …, button: true)` to `_RoundIconButton`, heatmap cells ("Dec 3, completed"), nav destinations already have labels. Then test with TalkBack. |
| A2 | MEDIUM | **Touch targets under 48×48 dp:** round action buttons are 36 dp (habit_card.dart:244); year-view heatmap cells are 16 dp (heatmap_grid.dart:205); month cells 32 dp; "Edit Log" text button ~28 dp tall. Google's accessibility guidance recommends ≥48 dp. | Increase hit area (wrap in `SizedBox(48)` / `InkResponse` with padding) without changing the visible size. |
| A3 | LOW–MED | **Contrast:** `textTertiary` #6B6B6B on black ≈ 3.9:1 (on #0D0D0D ≈ 3.7:1), below WCAG AA 4.5:1 for small text; it is used at 12 px for labels (calculated, not tool-measured). `textSecondary` #A3A3A3 ≈ 8:1 passes. | Lighten tertiary to ≈ #8A8A8A (≥ 5:1). Design decision. |
| A4 | LOW | Colour is the only cue in the activity strip/heatmap (completed vs partial vs missed). | Add pattern/label or semantics text. |
| A5 | LOW | Settings "Animations" and "Haptics" toggles are stored but **no widget reads them** — the switches do nothing. | Wire them up or remove (product decision). Do not ship a non-functional setting to Play reviewers/users unknowingly. |
| A6 | LOW | Launcher icon is `ic_launcher.png` in `mipmap-*`; confirm it is the intended artwork (default Flutter icon is a policy-neutral but unbranded placeholder) and that an adaptive/monochrome icon exists. Launcher label is lower-case `canopy`. | Developer to confirm branding. |
| A7 | INFO | Dark theme only; no light theme; no system-theme following. | By design. |
| A8 | INFO | Landscape and tablet/foldable layouts untested. | DEVICE pass in 09/12. |
| A9 | INFO | Right-to-left languages and localisation: all strings are hard-coded English; date text uses the English locale. | Fine for an English-only release; declare English only in the listing. |

## Not verified
TalkBack behaviour, switch access, font-size changes while running, reduced-motion, screenshots on the physical OnePlus phone, landscape, keyboard overlap in the Add-habit form on a real IME.
