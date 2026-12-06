# STATE.md — Live Project Status

> **Agents: rewrite this file at the end of every session.** Keep it short and current.

**Last updated:** 2026-12-02 (D-033 update plan phase 5: verification close-out; the 5-phase plan is done)
**Current milestone:** M9 — the human's 5-phase update plan: all 5 phases done, waiting for a human playtest
**Next action:** Human playtest of D-029 … D-032 (desktop and the fresh `build/web/`; a real controller if one is at hand), then commit phases 1–5 on `house-updates` when the human asks. Open items: model licences (`CREDITS.md`), star thresholds.

## Environment

| Item | Value |
|---|---|
| Godot version | `4.7.2.stable.arch_linux.ed1daf0bf` |
| Renderer | `gl_compatibility` (Compatibility) |
| Perspective | Orthographic isometric camera over floor-plane sims (`D-025`) |
| Target | Web (itch.io), played on desktop: keyboard + mouse, keyboard only (arrows / IJKL aim) or gamepad (any controller, D-029). No touch controls |
| Art sourcing | Kenney CC0 props, supplied room dioramas / golden items / Bean / Mama models (`CREDITS.md`) |
| Audio sourcing | Synthesized 16-bit mono 22050 Hz WAVs (`D-012`, `tools/generate_audio.py`) |
| Editor tooling | Beckett MCP Lite 1.17.0 (`D-016`), editor must be open on the project |
| Web export | Template `web_nothreads_release.zip` installed |

## Code Map

- Autoloads: `EventBus` (11 signals), `GameState` (run timer, falls, bonks, treasures, pause, volume, best time, stars), `AudioDirector` (music layers, SFX pool, Mama's voice), `InputDevice` (last used device, controller count, `prompts` lookup; D-029), `BeckettRuntime`.
- `scripts/main.gd`: Title → House → Results. `scripts/ui/`: main menu `title.gd` (D-032: baby room built live in a SubViewport via `HouseBuilder.build_single_room`, Bean wandering on `CrawlSim`; `main_menu` in JSON), `ModalPanel` base → `AchievementsPanel`, `SettingsPanel` (volume, Reset Save Data → `GameState.reset_save()`), `CreditsPanel` (`credits`), `TutorialPopup` + `TutorialArt` (4 drawn, animated slides from `tutorial`; auto before the first run via `GameState.tutorial_seen`, also in the pause menu), pause menu, results, `UiFocus` (safe deferred focus), `GamepadBadge`. Every screen / modal focuses its main button; A / B work through `ui_input`. HUD has a `pause_btn` (no focus).
- Achievements (D-031): defs in `achievements` (JSON); `GameState.unlock()` / `is_unlocked()` / `achievements` (saved in `[achievements]`), fed by `EventBus` (`room_entered`, `treasure_found`, `exhausted`, `goal_reached`, `cat_bumped`) and emitting `achievement_unlocked`. UI: `AchievementToast` (made by `MainController`), `AchievementIcon` (drawn badges), `AchievementsPanel` (gallery, main menu).
- Hazard and pickups (D-030): `CatNpc` (Mochi, `hazards.cat`: patrol, coat shader `shaders/cat_coat.gdshader`, posed-bounds fit via `ModelFit.posed_aabb`, ground solve), checked in `HouseLevel._check_cat` (knock-over, stamina, immunity, meow / hiss, `EventBus.cat_bumped`). Milk bottles (`pickups.milk`, `HouseLevel._check_milk`). `GameState` counts `cat_bumps` and `milk`, scores golden-item bonuses and drops best times under 3 s.
- Input (D-029): `HouseInput` (any controller's sticks, trigger hysteresis, aim keys, mouse takeover, aim falls back to straight ahead; testable with `feed()`). `CrawlSim` pivot steering for turns over 30° (`crawl.pivot_*`). `call_mom` (Space / A): Mama answers with a room hint and a floor arrow.
- `scripts/house/`: `HouseConfig` (loads `data/house.json`, binds input), `FloorCollision` (rects + bucket grid), `CrawlSim`, `RunSim`, `HouseBuilder`, `Cutout` + `shaders/world_cutout.gdshader`, `IsoCamera`, `BabyAvatar`, `BalanceGizmo`, `MomNpc`, `HouseHud`, `ModelFit`, `HouseLevel`. Nursery (`D-028`): `NurseryKit` (procedural props via `"kit"` in a room's props, room `"wall_paint"`), `Spinner` (crib mobile).
- Floor (`D-027`): `FloorContact` (mesh hull floor collider), `FloorMap` (rug heights + auto colliders), `FloorBake` → `data/floor_bake.res`, written by `tools/bake_floor.gd`. **Re-bake after changing rooms/props/doors/walls/`floor` or the baby/Mama models** (a test fails when stale).
- UI theme: `assets/ui/cozy_theme.tres` (project theme).
- Tests: `tests/house_tests.gd` (243 incl. a harness check that every test ran (`EXPECTED_TESTS`, update it when adding tests): collision, crawl incl. pivot turns, run, input / gamepad / prompts, cat patrol / bump / immunity, milk, rebalance, achievements / toast / gallery / save, layout, scoring incl. golden bonuses, save cleanup, nursery, floor, title → Mama → results flow with call Mama, pause / results / title focus; D-032 main menu, settings / reset, credits, tutorial pages + first run, HUD pause button, pause How to Play; D-033 real controller events pushed through the viewport: D-pad / A / B / Start across menu, panels, slides and pause). Windowed captures: `tests/house_capture.gd` (optional `poses` or `room`; scripted aim goes through `HouseLevel.aim_override`).

## Milestone Progress

| Milestone | Status | Notes |
|---|---|---|
| M0–M7 | superseded | Lane-mode milestones; that code was removed in `D-026` (git `b5faf51` holds the 2026-12-01 version) |
| M8 House mode | 🟨 code complete | pending human playtest (`M8-5`), hazards + licences (`M8-6`) |
| M9 Update plan | 🟩 done (pending human playtest) | P1 controls (D-029) ✅ · P2 cat + milk + rebalance (D-030) ✅ · P3 achievements (D-031) ✅ · P4 menu / tutorial / pause button (D-032) ✅ · P5 verification + docs (D-033) ✅ |

## Known Issues

- Mochi and the milk bottles are the only hazard / pickups; licences of the cat and bottle models unconfirmed (`CREDITS.md`). Living-room and parents'-room colliders (`colliders_frac`) are estimated from top-down renders. Room-model licences unconfirmed (`CREDITS.md`).
- Star thresholds (`scoring.max_mishaps` 3, `max_time_sec` 120) are guesses.
- `build/web/` was exported 2026-12-02 (D-033: pck 13.5 MB, wasm 39.5 MB); re-export after further changes.
- Headless test runs report ObjectDB leaks / "resources still in use" at exit (benign).
- After many Godot runs in a row, `.godot/uid_cache.bin` can go stale ("Unrecognized UID uid://ba0803vjvscdt", the bus layout): `godot --headless --path . --import` fixes it.
- Work is on branch `house-updates`: `31d26be` = house-mode baseline (D-021 … D-028). Phases 1–5 are uncommitted in the working tree. Not pushed (no remote).
- Real controllers in real browsers are untested (no hardware here); trigger mapping varies by browser. Gamepad input may not unlock web audio in some browsers.

## Housekeeping

- 2026-12-02 (`D-026` follow-up, human: "Hapus juga"): deleted `docs/` (lane-mode design docs), Kenney Cube Pets and Mini Characters, the milk bottle model (never committed, gone for good; the source `../AssetTransit/baby_milk_bottle.glb` remains), 9 unused Kenney furniture models and 11 unused SFX; `tools/generate_audio.py` only makes the sounds in use. Web pck 13.9 → 12.5 MB. The rest are in git `b5faf51`. `../GDD.md` / `../TDD.md` are now the design docs.

## Ideas Parking Lot (do not implement without approval)

- More hazards in the house (toys on the floor, a slippery puddle in the kitchen, the robot vacuum `../AssetTransit/roomba.glb`).

## Last Session Report

Task: D-033 — update plan phase 5: verification and docs (human request)
Done: coverage audit against the plan's list (90° / −90° / 180° pivot turns, trigger hysteresis + aim fallback, cat patrol / bump, 5 unlocks, UI focus were already covered); added real controller events through the viewport (17 tests) and a harness count check; made the Mama-hint flow check frame-rate independent (it failed once under load); floor re-bake gives a byte-identical file; string scan: only `·` on the results screen is non-ASCII (Latin-1, in the embedded font); Web export + browser run: menu renders, How to Play opens by click, slides flip with Enter, no console errors (the run itself was not reached: the browser pane was hidden, which stops the page's frame loop).
Tests: 243 passed, three runs in a row. Headless smoke clean.
Open: human playtest; commit when asked.

## Previous Session Report (D-032)

Task: D-032 — update plan phase 4: main menu, How to Play slides, HUD pause button (human request)
Done: menu over the live baby room with Bean wandering (real CrawlSim); `ModalPanel` base; Settings (volume, Reset Save Data with confirm), Credits (JSON), achievements gallery on the base; 4 animated drawn tutorial slides with device-aware button names, auto before the first run, also in the pause menu; HUD `|| Pause` button. `HouseBuilder.build_lighting` shared with the level.
Tests: `house_tests.gd` 225 passed; 9 mutants all caught. Headless smoke clean. Windowed captures: menu, 4 slides, settings, credits, HUD, pause menu + slides.
Open: phase 5.

## Previous Session Report (D-031)

Task: D-031 — update plan phase 3: 5 achievements + toast + gallery (human request)
Done: achievement defs in JSON; tracking + save in `GameState` from gameplay signals (new `treasure_found`, `exhausted`, `achievement_unlocked`); drawn badges; sliding, queued toast above every screen; gallery modal with an Achievements button on the title.
Tests: `house_tests.gd` 177 passed (a mutation run without two hooks fails 7). Headless smoke clean. Windowed captures: toast in game, gallery on the title.
Open: phase 4.

## Previous Session Report (D-030)

Task: D-030 — update plan phase 2: Mochi the cat, milk bottles, rebalance (human request)
Done: cat model imported and fitted from its posed bounds (Z-up bind pose), coat shader, data-driven patrol kitchen ↔ hallway ↔ parents' room, meow / hiss SFX, bump = knock-over + stamina + immunity + `cat_bumped`, rest at path ends; milk bottles (+35, ends a rest); refill 65 / rest 2.0 s; coat rack moved and floor re-baked; golden-item time / mishap bonuses; best times under 3 s dropped.
Tests: `house_tests.gd` 153 passed (a mutation run fails 11). Headless smoke clean. Windowed captures: patrol, bump with caption, flee into the parents' room.
Open: phase 3; playtest of the cat's timing (`hazards.cat.speed_mps`, `pause_sec`) and the milk amounts.

## Previous Session Report (D-029)

Task: D-029 — update plan phase 1: controls go anywhere + full gamepad / console support (human request)
Done: measured the stall (90° → 60° after 10 s; 180° never turned, Bean crawled backwards). Added `CrawlSim` pivot steering (90° / 180° in ~3 s, 0 falls, balance rules intact), `HouseInput` (any controller, left or right stick, trigger hysteresis 0.55 / 0.30, arrows / IJKL / D-pad aim, aim falls back to straight ahead), the `InputDevice` autoload with live Q/E/A/D ↔ LB/RB/LT/RT prompts in the HUD, gizmo and title, a controller badge, call Mama (bubble, Mama's hint caption and floor arrow), P to pause, gamepad A/B in every menu, and focus on every screen's main button.
Tests: `house_tests.gd` 114 passed (a mutation run without pivot / hysteresis fails 7). Headless smoke clean. Windowed captures: gamepad prompts, Mama's arrow, pause focus; `house_capture.gd` still runs.
Open: human playtest with a real controller in a browser; phase 2.

## Previous Session Report (D-028)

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
