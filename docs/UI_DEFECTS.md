# Kairos UI & UX Defects Audit

**Audited:** 2026-11-28  
**Scope:** All screens in `lib/app/`, `lib/core/widgets/`, `lib/features/*/`  
**Target device:** Vivo/iQOO `I2011` (`3086027538000H5`, Android, 1080×2408) + widget/unit harness.

---

## 1. Design System & Visual Depth Defects
| ID | Area | Defect | Severity | Fix Plan |
|---|---|---|---|---|
| UI-01 | `core/widgets/pill_button.dart` | `PillButton` is flat (2px-style single `BoxShadow`, no top highlight, no 3D extrusion edge, no spring press travel). | High | Replace/upgrade with `DepthButton` (top gradient, 5dp extrusion edge, 1.5px 55% white top highlight, warm shadow, 4dp press travel). |
| UI-02 | `core/widgets/surface_card.dart` | `SurfaceCard` is flat white/charcoal with uniform 1dp border and generic grey shadow. | High | Introduce `RaisedCard` (top-left light source, top highlight, bottom darker edge, warm-tinted shadow) and `InsetWell` (inner shadow top/left, highlight bottom). |
| UI-03 | `core/widgets/kairos_segmented_control.dart` & `Switch` | Standard `Switch.adaptive` and flat segmented controls lack tactile depth. | Medium | Build `DepthSwitch` (glossy knob with track shadow + squash/stretch) and `DepthSegmentedControl` (InsetWell track + raised sliding thumb). |
| UI-04 | `app/shell/kairos_bottom_nav.dart` | Floating tab bar uses flat outline Lucide icons and a 2D tinted capsule without depth or 3D icon swap/bounce. | Medium | Upgrade to `GlassPanel` pill with depth, raised sliding indicator, and `Kairos3DIcon` with subtle bounce on selection. |
| UI-05 | Global Iconography | Every screen uses thin 1.5px outline Lucide icons (`clock`, `alarmClock`, `timer`, `flame`, etc.), making tiles feel wireframe-like. | High | Build `Kairos3DIcon(name, size, tint, state)` soft-3D object icon system (CustomPainter + `ui.Image` cache + `assets/icons3d/<name>@2x.webp` slot) with jewel-tone squircle tiles. |

---

## 2. Home (`Now` Tab — `lib/app/shell/kairos_shell.dart`)
| ID | Area | Defect | Severity | Fix Plan |
|---|---|---|---|---|
| UI-06 | Header | No time-aware greeting or subtle sky tint; Settings button is a flat translucent circle. | Medium | Add greeting ("Good morning/afternoon/evening") + subtle dawn/day/dusk/night sky tint + `DepthButton.icon` for Settings. |
| UI-07 | Clock | Seconds tick abruptly without smooth rolling transition. | Low | Add smooth rolling digit transition (`AnimatedSwitcher` / slide-fade respecting Reduce Motion). |
| UI-08 | Empty bottom half | Below the 2-column bento grid, "HAPPENING NOW" shows a dead-end `"No moment in progress."` card and leaves the bottom half blank. | High | Add **"Up next"** smart hero card (live Timer/Focus -> Next Alarm -> Next Moment -> Setup prompt), **4 Quick Action DepthButtons** (New alarm, 5m timer, Start focus, New moment), live Instrument Bento facts, and **"Today"** section (7 raised streak dots + upcoming moments this week). |
| UI-09 | First-run experience | New users see empty Alarms and Moments with no guidance. | Medium | Add sample moment/alarm seed option or 3-step lightweight coach marks on first launch. |

---

## 3. Alarm List (`lib/features/alarm/presentation/alarm_page.dart`)
| ID | Area | Defect | Severity | Fix Plan |
|---|---|---|---|---|
| UI-10 | Floating "Add Alarm" FAB | `PillButton` inside `Scaffold.floatingActionButton` has no width constraint / `centerFloat` location, causing it to clip off the left edge of the screen. | Critical | Center `DepthButton.fab` using `FloatingActionButtonLocation.centerFloat` with intrinsic pill width (`minWidth: 168`). |
| UI-11 | Snooze creates permanent item | `AlarmWatcher` calls `notifier.add(label: 'Snooze · ...')`, creating an editable permanent alarm row in the list. | Critical | Store `snoozedUntilUtc` on the original `Alarm` and render a `"Snoozed until HH:MM"` chip on that card; never create a new list item. |
| UI-12 | Disabled alarm legibility | Off alarms use `FontWeight.w300` + `textTertiary`, looking dead/unreadable. | Medium | Keep `FontWeight.w600` on time digits when off, using muted secondary contrast. |
| UI-13 | Missing "Next alarm" hero & swipe-delete | No summary hero at the top ("Rings in 5h 20m, Tomorrow 06:30") and no swipe-to-delete with Undo. | Medium | Add `NextAlarmHero` at top, `Dismissible` swipe-to-delete with Undo snackbar, and an Alarm Reliability warning banner if any permission/OEM check fails. |

---

## 4. Edit Alarm (`lib/features/alarm/presentation/alarm_editor_page.dart`)
| ID | Area | Defect | Severity | Fix Plan |
|---|---|---|---|---|
| UI-14 | Sticky Save & bottom overlap | Bottom `Save Alarm` button can crowd/obscure last content and lacks gradient fade + safe-area polish; no unsaved-changes guard. | High | Pin `DepthButton` Save bar in a bottom `SafeArea` container with top gradient fade, add `bottom: 100` list padding, and guard back navigation when dirty. |
| UI-15 | Time picker | Small `SurfaceCard` with hairline `w200` digits that opens a generic Material dialog. | High | Replace with a large inline 3D wheel time picker (`ListWheelScrollView` with haptic ticks) directly at the top of the editor. |
| UI-16 | Day selector | 1-letter chips (`M T W T F S S`) with no quick presets (`Once`, `Weekdays`, `Weekends`, `Every day`) and no live summary ("Once · Tomorrow Sun 29 Nov"). | Medium | Add quick preset chips + accessible day chips + live human-readable summary line. |
| UI-17 | 90-Minute Sleep Cycles bug | `_buildCycleChip` adds `cycles * 90` minutes to `DateTime.now()` instead of subtracting from the chosen alarm time `T`. | Critical | Fix formula: `bedtime = alarmTime - (N * 90 min) - 15 min` for 4, 5, 6 cycles; tapping shows `"Go to bed by HH:MM"` confirmation chip. |
| UI-18 | Collapsible sections & missing options | All options are in one long flat list; missing snooze length (5/10/15m), max snoozes, vibration toggle, math difficulty, shake sensitivity. | High | Group into clean collapsible `RaisedCard` + `InsetWell` sections: Sound, Wake gently, Dismiss, Snooze, Sleep cycles; move Delete to destructive button with Undo. |

---

## 5. Alarm Ring Screen (`lib/features/alarm/presentation/alarm_ring_page.dart`)
| ID | Area | Defect | Severity | Fix Plan |
|---|---|---|---|---|
| UI-19 | Dismiss interaction | Uses a standard tap button instead of a deliberate slide-to-dismiss 3D knob. | High | Build a full-width `InsetWell` slide-to-dismiss track with a 3D draggable knob + Snooze `DepthButton` showing snooze length. |
| UI-20 | Math Puzzle challenge | Opens a generic `AlertDialog` with system keyboard (`17 + 9 = ?` hardcoded). | High | Build an inline/full-screen Math Puzzle with randomized problems by difficulty, custom 3D number pad, right/wrong feedback, new problem on wrong answer, and progress counter. |
| UI-21 | Shake challenge | Opens an `AlertDialog` with a fake `"Shake count +1"` button instead of real motion sensing. | High | Use device accelerometer (`sensors_plus` / native sensor channel) with a live shake-strength meter that fills to dismiss (plus accessible tap fallback). |

---

## 6. Other Instruments & Screens
| ID | Area | Defect | Severity | Fix Plan |
|---|---|---|---|---|
| UI-22 | `TimerPage` | Local widget state only; stops when closed; single timer only; generic `AlertDialog` on finish. | High | Move timer state to a Riverpod `TimerNotifier` with UTC `endTimeUtc`, native notification/alarm scheduling, multi-timer support, and Depth UI + 3D icon. |
| UI-23 | `StopwatchPage` | Local widget state only; resets on leaving screen; `_laps` records total elapsed instead of split lap duration. | High | Move stopwatch state to a Riverpod `StopwatchNotifier` with persisted start/accumulated ms, true split durations, best/worst lap badges, and Depth UI. |
| UI-24 | `FocusPage` | `_completedSessions = 3` is hardcoded; ambient sounds don't play audio; local state resets on exit. | High | Persist focus sessions & 7-day streak in `FocusNotifier`, add real synthesized/looping ambient audio or platform player, and upgrade UI to Depth + 3D icons. |
| UI-25 | `WorldClockPage` | Uses flat cards and outline icons. | Medium | Upgrade to `RaisedCard`, `InsetWell` search, `Kairos3DIcon`, and ensure city add/remove/reorder/Time-Travel sync smoothly. |
| UI-26 | `Moments` & `Settings` & `WidgetStudio` | Inconsistent flat cards, outline icons, and dialogs. | Medium | Roll out Depth System + `Kairos3DIcon` consistently across Moments, Widget Studio, Settings, dialogs, sheets, and snackbars. |
