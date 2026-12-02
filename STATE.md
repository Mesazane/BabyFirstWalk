# STATE.md — Live Project Status

> **Agents: rewrite this file at the end of every session.** Keep it short and current.

**Last updated:** 2026-12-02 (D-027 floor collision: nothing sinks into the floor)
**Current milestone:** M8 — House mode (D-025 / D-026) code complete → human playtest
**Next action:** Human playtest in the editor (F5) or a fresh Web export: crawl feel (`crawl.*` in `data/house.json`), run balance (`run.instability`, `arm_torque`, `roll_kick`), energy costs, camera sizes, star thresholds (`scoring`). Then decide hazards for the house. `build/web` is stale (export on hold); scratch exports run fine in the built-in browser.

## Environment

| Item | Value |
|---|---|
| Godot version | `4.7.2.stable.arch_linux.ed1daf0bf` |
| Renderer | `gl_compatibility` (Compatibility) |
| Perspective | Orthographic isometric camera over floor-plane sims (`D-025`) |
| Target | Web (itch.io), played on desktop (keyboard + mouse; gamepad mapped). No touch controls |
| Art sourcing | Kenney CC0 props, supplied room dioramas / golden items / Bean / Mama models (`CREDITS.md`) |
| Audio sourcing | Synthesized 16-bit mono 22050 Hz WAVs (`D-012`, `tools/generate_audio.py`) |
| Editor tooling | Beckett MCP Lite 1.17.0 (`D-016`), editor must be open on the project |
| Web export | Template `web_nothreads_release.zip` installed |

## Code Map

- Autoloads: `EventBus` (7 signals), `GameState` (run timer, falls, bonks, treasures, pause, volume, best time, stars), `AudioDirector` (music layers, SFX pool, Mama's voice), `BeckettRuntime`.
- `scripts/main.gd`: Title → House → Results. `scripts/ui/`: title (live crawling Bean preview), pause menu, results.
- `scripts/house/`: `HouseConfig` (loads `data/house.json`, binds input), `FloorCollision` (rects + bucket grid), `CrawlSim`, `RunSim`, `HouseBuilder`, `Cutout` + `shaders/world_cutout.gdshader`, `IsoCamera`, `BabyAvatar`, `BalanceGizmo`, `MomNpc`, `HouseHud`, `ModelFit`, `HouseLevel`. Nursery (`D-028`): `NurseryKit` (procedural props via `"kit"` in a room's props, room `"wall_paint"`), `Spinner` (crib mobile).
- Floor (`D-027`): `FloorContact` (mesh hull floor collider), `FloorMap` (rug heights + auto colliders), `FloorBake` → `data/floor_bake.res`, written by `tools/bake_floor.gd`. **Re-bake after changing rooms/props/doors/walls/`floor` or the baby/Mama models** (a test fails when stale).
- UI theme: `assets/ui/cozy_theme.tres` (project theme).
- Tests: `tests/house_tests.gd` (60: collision, crawl, run, layout, scoring, nursery, floor, title → Mama → results flow). Windowed captures: `tests/house_capture.gd` (optional `poses` or `room`).

## Milestone Progress

| Milestone | Status | Notes |
|---|---|---|
| M0–M7 | superseded | Lane-mode milestones; that code was removed in `D-026` (git `b5faf51` holds the 2026-12-01 version) |
| M8 House mode | 🟨 code complete | pending human playtest (`M8-5`), hazards + licences (`M8-6`) |

## Known Issues

- No hazards or milk in the house yet. Living-room and parents'-room colliders (`colliders_frac`) are estimated from top-down renders. Room-model licences unconfirmed (`CREDITS.md`).
- Star thresholds (`scoring.max_mishaps` 3, `max_time_sec` 120) are guesses.
- `build/web/` is stale; re-export before sharing.
- A local `user://save.cfg` written by old test runs holds a fake best time (~0.27 s) and shows on the title until it is deleted by hand.
- Headless test runs report ObjectDB leaks at exit.
- Nothing since git `b5faf51` is committed: all of D-021 … D-026 (house mode included) exists only in the working tree.

## Housekeeping

- 2026-12-02 (`D-026` follow-up, human: "Hapus juga"): deleted `docs/` (lane-mode design docs), Kenney Cube Pets and Mini Characters, the milk bottle model (never committed, gone for good; the source `../AssetTransit/baby_milk_bottle.glb` remains), 9 unused Kenney furniture models and 11 unused SFX; `tools/generate_audio.py` only makes the sounds in use. Web pck 13.9 → 12.5 MB. The rest are in git `b5faf51`. `../GDD.md` / `../TDD.md` are now the design docs.

## Ideas Parking Lot (do not implement without approval)

- Hazards in the house (toys on the floor, the cat, a slippery puddle in the kitchen).

## Last Session Report

Task: D-028 — Bean's room as a real nursery (human request)
Done: `NurseryKit` procedural props (crib + turning mobile, changing table, rocker, toy chest, toy shelf, teddy, foam play mat, blocks, ring stacker, ball) and wall decor (bunting, BEAN plaques, frames, cloud/star/moon decals), room `wall_paint`, new baby-room layout in `data/house.json`, floor re-baked, `room` capture mode.
Tests: `house_tests.gd` 60 passed. Headless smoke clean. Windowed room captures. Scratch Web export OK (pck 12.5 MB); not opened in a browser this time (local server not allowed).
Open: 7 Kenney models are now unused (bed, round rug, bear, bookcase, floor lamp, open box, pillow); human look at the nursery.

## Previous Session Report (D-027)

Task: D-027 — floor colliders so Bean and other objects never sink into the floor (human request)
Done: measured penetration with CPU skinning (toes −9 cm, face-plant −29 cm, run −14 cm, Mama −3 cm); added `FloorContact` (per-bone hull floor collider), a ground solve in `BabyAvatar` and `MomNpc`, recalibrated crawl contact heights and fall poses (data in `avatar.*`), `FloorMap` (rugs as floor height, 90 auto colliders for uncovered furniture), the bake tool + `data/floor_bake.res`, and a broadphase grid in `FloorCollision`.
Tests: `house_tests.gd` 56 passed (a mutation run without the ground solve fails 3 floor tests). Headless smoke clean. Windowed pose sheet, side views at floor level, full level run. Scratch Web export: level loads in about a second, no warnings.
Open: human playtest of the new crawl height (hips higher, hands/knees on the floor) and the fall poses.

## Previous Session Report (D-026)

Task: D-026 — delete the legacy lane mode. Removed the lane code, slimmed core/UI scripts, live crawl preview on the title, project theme, polygon stars. 42 tests passed.

## Previous Session Report (D-025)

Task: D-025 — house mode from the human's floor plan (`../MapLayout.png`)
Done: new `scripts/house/`, `scenes/house/house.tscn`, `data/house.json`, room dioramas and golden items; cutaway shader; Esc closes the pause menu.
Tests: `house_tests.gd` 38 passed; the old `run_tests.gd` 138 passed (since removed). Test Web export ran in the built-in browser.

## Previous Session Report (D-024)

Task: D-024 — filled milk bottle model for the milk pickup
Done: added `assets/models/milk/`; `PropFactory.milk_bottle()` now uses it; glow softened.
Tests: `run_tests.gd`: 138 passed, 0 failed (3 new D-024 checks). Headless smoke `--quit-after 120`: clean. Windowed capture in the bedroom.
Open: licence of the supplied bottle model (`CREDITS.md`).

## Previous Session Report

Task: D-023 — Mama (restyled low-poly girl) waits alone at the goal
Done:
- Added `assets/models/mom/`; removed Papa from view, captions, voice rotation, UI text and the results polaroid; moved the end wall back; dimmed the goal lamp.
- New props in `../AssetTransit/` (not used by the game yet): `pacifier_emas.glb`, `botol_susu.glb`, `sepatu_bayi_emas.glb`.
Tests:
- `run_tests.gd`: 135 passed, 0 failed. Headless smoke `--quit-after 120`: clean.
- Windowed captures: Mama's feet 1.23 m clear of the wall; welcome and hug poses; title and results screens.
Open: human playtest of the goal; licences of the supplied models (`CREDITS.md`).

## Previous Session Report

Task: D-022 — replace the primitive baby with the skinned `Bayi.fbx` model
Done:
- Painted skin, eyes, shirt and trousers; added `assets/models/baby/`; rewrote the body of `baby_3d.tscn` and the posing code in `baby_3d.gd`.
Tests:
- `run_tests.gd`: 133 passed, 0 failed (3 new D-022 pose checks). Headless smoke `--quit-after 120`: exit 0.
- Windowed Godot captures: a pose sheet (crawl, stand, walk, braced, hugged, event, bonked, fallen) and title + crawl/stand/walk in game.
Open: human playtest of the motion; facial expressions; model licence (`CREDITS.md`).

## Previous Session Report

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
