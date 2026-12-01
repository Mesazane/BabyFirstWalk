# STATE.md — Live Project Status

> **Agents: rewrite this file at the end of every session.** Keep it short and current.

**Last updated:** 2026-12-01 (hazards collide by real sideways width `D-021`; 2D view removed `D-020`; free movement `D-019`)
**Current milestone:** M7 — Free Movement & Two-Axis Balance (code complete) → M5/M6/M7 human playtest
**Next action:** Human playtest in the editor or a fresh Web export (`M7-6`, `M6-9`, `M5-1`): tap W in rhythm, A/D sideways, S lean back. Tune `stages.*.lateral_speed`, `pitch_lean_at_ref`, `lean_back_rate`, `movement.momentum_tau` and `view_3d.camera` in the JSON. Check that rooms are not too easy now that narrow hazards leave gaps (`D-021`): widen props + `lateral_width_px` together, or add spawns. The human asked to hold the Web re-export for now (`build/web` predates D-019).

## Environment

| Item | Value |
|---|---|
| Godot version | `4.7.2.stable.arch_linux.ed1daf0bf` |
| Renderer | `gl_compatibility` (Compatibility), 3D view layer |
| Perspective | 3D only (`D-020`), chase camera straight behind the baby (`D-019`); invisible 2D gameplay sim underneath |
| Target | Web (itch.io) + Desktop + Mobile (Android/iOS with Touch HUD `D-014`) |
| Scope preset | Full implementation (`D-013`) |
| Art sourcing | 3D primitives + Kenney CC0 models (`D-017`, `D-018`, `CREDITS.md`); old 2D vector nodes kept hidden (`D-011`) |
| Audio sourcing | Synthesized 16-bit mono 22050 Hz WAVs (`D-012`, `tools/generate_audio.py`) |
| Editor tooling | Beckett MCP Lite 1.17.0 (`D-016`), editor must be open on the project |
| Web export | Template `web_nothreads_release.zip` installed; `build/web/` exported 2026-12-01 |

## Milestone Progress

| Milestone | Status | Notes |
|---|---|---|
| M0 Bootstrap | ✅ complete | `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`, `Config`/`EventBus`/`GameState` |
| M1 Core Feel | ✅ complete | `StepJudge`, `WobbleModel`, `EnergyModel`, `Baby` state machine, `LimbRig` |
| M2 Lanes & Hazards | ✅ complete | static blocks, zones, ball, vacuum, cat, milk |
| M3 World & Flow (First Playable) | ✅ code complete | Web build tested in the built-in browser (`M3-8`); friend playtest pending (`M3-9`) |
| M4 Juice/Art/Audio/UI | ✅ complete | HUD, Title, Pause, Results, Touch HUD, Debug overlay, audio |
| M5 Balance & Ship | 🟨 partial | Pending human playtests, itch.io upload |
| M7 Free movement (D-019) | 🟨 code complete | tap-step, free sideways, pitch/momentum balance; pending playtest (`M7-6`) |
| M6 3D conversion | 🟨 code complete | `scripts/view3d/*`, `scenes/view3d/*`; pending human playtest (`M6-9`), optional 3D VFX (`M6-10`) |

## Mechanic Implementation Status

| ID | Mechanic | Status | Tests |
|---|---|---|---|
| MC-01 | Input handling (D-019 tap step / held move / lean back) | ✅ | `AT-01`, `AT-12`, auto-alternate test (headless pass) |
| MC-02 | Step judge | ✅ | `AT-02`, `AT-03` (headless pass) |
| MC-03 | Step execution | ✅ | `AT-04` (headless pass) |
| MC-04 | Wobble model (roll + pitch/momentum, D-019) | ✅ | `AT-05`–`07` + D-019 pitch sims (headless pass) |
| MC-05 | Fall & stun | ✅ | `Baby._check_wobble_fall` + stats wired |
| MC-06 | Brace | ✅ | `WobbleModel.tick_braced` unit test pass |
| MC-07 | Energy | ✅ | `EnergyModel` + `AT-14` pass |
| MC-08 | Free lateral movement (D-019) | ✅ | `AT-08` rewrite + `LateralModel` tests pass |
| MC-09 | Hazards & zones | ✅ | `AT-09`–`11` + ball/cat trigger & reset pass |
| MC-10 | Pickups | ✅ | `MilkBottlePickup` collect + checkpoint restore pass |
| MC-11 | Transition events | ✅ | `AT-13` pull-up pass |
| MC-12 | Rooms/checkpoints | ✅ | `AT-14` Hallway respawn pass |
| MC-13 | Goal & results | ✅ | `AT-15` star scoring + Polaroid screen pass |
| MC-14 | Audio compass | ✅ | `AudioDirector.get_compass_clarity` + low-pass bus wired |

Legend: ⬜ not started · 🟨 in progress · ✅ done and tested

## 3D View Layer (D-017)

- `world.tscn` = empty containers + `Baby` + `View3D`; `WorldBuilder` builds everything from the JSON, then `_bind_view_3d()` binds the view; `_snap_cameras()` on reset/respawn/teleport.
- Files: `view_mapper.gd` (pure px→m), `model_fit.gd`, `prim3d.gd`, `prop_factory.gd`, `chase_camera_3d.gd`, `baby_3d.gd` (+ `baby_3d.tscn`), `hazard_view_3d.gd`, `pickup_view_3d.gd`, `checkpoint_view_3d.gd`, `event_view_3d.gd`, `goal_view_3d.gd`, `room_view_3d.gd`, `view_3d.gd`.
- Debug: F1 overlay shows a `3d:` line (baby 3D pos, pose, roll, camera pos, pitch/yaw, view count).
- Screenshot harness: play `res://tests/preview_3d.tscn` via Beckett (exports `start_x`, `auto_walk`, `tour_xs`); excluded from export.

## Known Issues

- `build/web/` is stale (pre-D-019 controls); re-export before sharing.
- Fixed 2026-12-01: tests no longer write `user://save.cfg` (`GameState.persistence_enabled = false` in `tests/run_tests.gd`, guarded by a test). A local save written by earlier test runs may still hold a fake best time (~0.27 s) until it is reset by hand.
- `tools/balance_check.py` wobble sim is roll-only; pitch behaviour is covered by `tests/run_tests.gd` sims.

- Web build: the onboarding prompt's arrow glyphs (◀ ▶) render as boxes because the web build has no system font fallback. Pre-existing 2D HUD issue; fix by using ASCII or bundling a font.
- No sparkle/heart/dust/splash bursts since the 2D particles were removed (`D-020`); the 3D view has bonk stars, sweat and Zzz only (`M6-10`).
- Kenney cat keeps its own texture colours (not palette orange `#F2A04B`).
- Headless test runs report ObjectDB leaks at exit (pre-existing; fewer than before this session).
- Debug teleport (F3) past an uncompleted transition event triggers that event (pre-existing behaviour).

## Ideas Parking Lot (do not implement without approval)

- `pacifier` shield pickup (`pickups.pacifier` stretch goal, `M5-7`).

## Last Session Report

Task: M7-9 (D-021) — hazard colliders use real sideways widths instead of whole rows
Done:
- Added `lateral_width_px` to every hazard and to `milk_bottle`, measured from the 3D props. Hits are now `|baby.y − centre| < w/2 + baby_half_width_px` (`LateralModel.overlaps`, `HazardBase.hits_baby`, `Baby.overlaps_lateral`), replacing `occupies_any(get_occupied_lanes())` everywhere, including in the cat, zones, milk and block clamping.
- A static block alongside the baby is a side wall: no sideways entry, no bonk, no teleport. Pillow, puddle and rug depth are drawn from the same JSON value.
Tests:
- `run_tests.gd`: 130 passed, 0 failed. New: overlap maths; the baby slips past a narrow toy block while still inside the old row band; side wall; milk width; every 3D prop's width within 6 px of its collider.
- Smoke `--quit-after 120`: clean, exit 0.
- `balance_check.py`: Validation OK.
- Beckett: `tests/preview_3d.tscn` (temporarily at x=520 with a sideways drift, then restored). The baby walked past the middle-row toy block without a bonk, and there were no runtime warnings.
Decisions: `D-021`.
Next action: human playtest of the new gaps + `M7-6` tuning. Web re-export is on hold at the human's request.
Blockers/questions: none.
