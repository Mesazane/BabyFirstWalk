# DECISIONS.md — Architecture & Design Decision Log

> Append-only. New entries at the bottom. Format: **ID · Title · Status · Date**, then Context → Decision → Alternatives → Consequences. Reverse a decision by adding a new entry that supersedes it (never delete).
> Tuning changes to `data/house.json` (formerly `balance_and_levels.json`) get a one-line entry in the **Tuning Log** at the end.

---

## D-001 · Engine: Godot 4.x with GDScript · Accepted · 2026-12-01

- **Context:** solo/small team jam; need fast iteration, 2D, web export; agents must produce working code without a build toolchain.
- **Decision:** Godot 4.x (target 4.3+), GDScript with static typing, Compatibility renderer.
- **Alternatives:** Unity (heavier, slower web builds); Phaser/JS (fast web, weaker editor/scene tooling); Godot C# (extra setup).
- **Consequences:** web export limited to Compatibility renderer; JSON must be added to export filters.

## D-002 · Perspective: 2D side view with 3 depth lanes · Accepted · 2026-12-01

- **Context:** controls are only two alternating buttons; hazards still need to be avoidable. Route is one floor, no stairs (Bedroom → Hallway → Kitchen/Living Room).
- **Decision:** side-scrolling with 3 floor lanes (back/mid/front) and dedicated lane keys (W/S or ↑/↓). Lane = y-offset + z-index; collisions filter by lane in script.
- **Alternatives:** pure side view with jump (conflicts with "crawl/walk" fantasy); top-down with steering (needs analogue/extra inputs, weaker QWOP rhythm feel); full 3D (too costly).
- **Consequences:** lane switching costs energy + small wobble so it is a decision, not a free dodge. Art must support 3 readable lanes.

## D-003 · No rigid-body ragdoll; custom step + wobble model · Accepted · 2026-12-01

- **Context:** original idea is "QWOP-style" controls. True ragdoll physics are time-consuming to tune and hard for agents to test.
- **Decision:** baby is a plain node moved by discrete steps (distance per step = stage length × grade × combo × zone). Balance is a hidden `wobble` value (inverted-pendulum math). Visual limbs are procedural.
- **Alternatives:** `RigidBody2D` + joints ragdoll (unpredictable, hard to balance for fairness).
- **Consequences:** fully deterministic and unit-testable; no inertia/friction simulation. If the model feels too flat, increase `ambient_jitter`/`sway_per_step` rather than adding physics.

## D-004 · Data-driven balance & levels in one JSON · Accepted · 2026-12-01

- **Context:** many tuning values and level layouts; agents and designers must tune without editing code.
- **Decision:** `data/balance_and_levels.json` is the only source of numbers; spawn `x` is room-local. `tools/balance_check.py` (read-only) recomputes the energy budget and runs the wobble sanity sim from the JSON.
- **Alternatives:** Godot `Resource` files (editor-friendly but harder for agents to diff/validate).
- **Consequences:** `Config` autoload validates schema at boot; JSON must be included in exports.

## D-005 · Stage progression tied to rooms · Accepted · 2026-12-01

- **Context:** player asked for crawl → stand → walk progression with each stage harder.
- **Decision:** Bedroom = crawl, Hallway = stand (after Pull-up event), Kitchen & Living = walk (after Let-go event). Stage upgrade happens on event completion. Hallway lane 0 has *wall assist* (half instability) to give the stand stage a unique trade-off.
- **Alternatives:** mastery meter that unlocks stages dynamically (more systems, harder to teach).
- **Consequences:** respawning at a room-entry checkpoint replays the event.

## D-006 · Anti-mash rules · Accepted · 2026-12-01

- **Context:** a two-button game invites button mashing.
- **Decision:** presses faster than `min_interval` are rejected (no movement) and add a wobble kick; same-hand repeats move only 30 % and add a kick; ideal cadence sits in the perfect window (~0.35–0.60 s).
- **Consequences:** mashing is slower *and* less stable than rhythm; verified by design sim (mash ≈ 33 falls/60 s vs 0 for rhythm).

## D-007 · Audio compass is feedback only · Accepted · 2026-12-01

- **Context:** "direction hints through sound" was in the original idea, but the route is linear and left-to-right.
- **Decision:** parents' voice gets louder/clearer with proximity (volume + low-pass). No gameplay effect. Optional visual heart mirrors it.
- **Alternatives:** voice pan pointing to the safe lane (hard to read, adds failure modes).
- **Consequences:** MC-14 is a *Should*; cutting low-pass is last in cut order.

## D-008 · Failure model: "Sleepy" with generous checkpoints · Accepted · 2026-12-01

- **Context:** energy is the pressure system; hard failure would hurt a short game.
- **Decision:** energy 0 → Sleepy → respawn at last checkpoint with `respawn_energy` and `retries += 1`; entering a room lifts energy to `room_entry_floor`. Stars reward no-retry runs.
- **Consequences:** no game-over screen; difficulty is expressed through retries and stars, not lives.

## D-009 · Placeholder-first art, procedural limb animation · Accepted · 2026-12-01

- **Context:** art time is the main jam risk.
- **Decision:** ship grey-box with coloured shapes named by asset ID; baby animated by tweening separate limb sprites driven by `step_taken`.
- **Consequences:** art can be swapped without code changes; sourcing choice (vector / AI / CC0) is decided in M0-9 and logged below.

## D-010 · Keyboard + gamepad only; no touch, no remapping · Accepted · 2026-12-01

- **Decision:** two keyboard schemes active at once (A/D/W/S/Space and arrows/Space), plus gamepad. Touch and remapping are *Won't* for the jam.

---

## D-011 · Art sourcing: Option A — Procedural flat vector paper-cutout shapes · Superseded by D-018 / D-020 · 2026-12-01

- **Context:** need consistent, cute, readable art across 3 rooms, 9 hazards, pickups, parents, and procedural baby limb poses without external asset dependencies or style drift.
- **Decision:** render all world, character, hazard, pickup, and UI elements using Godot procedural flat vector shapes (`Node2D` `_draw()` / `Polygon2D`) with solid fills, rounded outlines (`#4A3428`), soft drop shadows, and exact palette values from `docs/ART_AND_UI_DIRECTION.md §2`.
- **Alternatives:** AI-generated sprites + manual rigging (Option B); mixed CC0 packs (Option C).
- **Consequences:** zero texture bloat, tiny Web/Mobile bundle size, crisp vector silhouettes at every resolution, and clean separation via asset IDs (`A-01`..`A-13`).

## D-012 · Audio sourcing: Synthesized original PCM WAV assets · Accepted · 2026-12-01

- **Context:** need 3 synced music layers, stage-specific step SFX, hazard tells, baby expressions, UI pops, and 6 parent compass voice clips under a small bundle budget with zero licensing risk.
- **Decision:** generate original 16-bit mono 22050 Hz WAV files deterministically via `tools/generate_audio.py` (Python stdlib only) into `assets/audio/`.
- **Alternatives:** third-party CC0 packs (`CREDITS.md` management, inconsistent volume/timbre).
- **Consequences:** 100% original zero-licence-risk audio, exact sample-locked 8.0 s music loops for seamless layer crossfading, total audio footprint under 3 MB.

## D-013 · Scope preset: Full implementation (12+ blocks equivalent) · Accepted · 2026-12-01

- **Context:** implementing the entire playable game from design handoff in one structured pass with Web + Mobile build readiness.
- **Decision:** implement all Must and Should items (`MC-01`–`MC-14`, Assist mode, Cat, Rug edge, Chair legs, Audio compass + low-pass, Combo VFX, Star rating) plus selected Could items (Polaroid ending frame, Star-based parent reaction, Parent voice subtitles toggle, Local best-time save).
- **Alternatives:** minimal MVP / cut-order reduction.
- **Consequences:** full design vision delivered cleanly while avoiding all *Won't* items (no stairs, no multiplayer, no key remapping, no procedural levels).

## D-014 · Mobile touch controls (supersedes D-010's "no touch") · Accepted · 2026-12-01

- **Context:** user requested mobile build support in addition to Web/Desktop.
- **Decision:** add an ergonomic on-screen landscape touch HUD (`scenes/ui/touch_controls.tscn`) with Left Hand, Right Hand, Lane Back, Lane Front, and holdable Brace buttons. Defaults to `Auto` (`DisplayServer.is_touchscreen_available()` or `OS.has_feature("mobile")`) with an `Auto / On / Off` selector in Title and Pause menus. Both keyboard schemes (`WASD+Space`, `Arrows+Space`) and full Gamepad controls remain active simultaneously.
- **Alternatives:** keyboard + gamepad only (unplayable on Android/iOS phones without external controllers).
- **Consequences:** seamless playability across Desktop, Web, Android, and iOS while preserving single-frame echo-free hand rhythm fidelity.

## D-015 · Scene-First Editor-Visible Scenes (replaces runtime-only `_draw()` and runtime spawning) · Superseded by D-020 · 2026-12-01

- **Context:** opening `world.tscn`, `baby.tscn`, `main.tscn`, and hazard/UI scenes in Godot Editor showed empty/blank viewports because visuals and world placements were generated only at runtime via `_draw()` and `WorldBuilder._build_world()`.
- **Decision:** convert all character, hazard, pickup, room, goal, HUD, touch pad, and world scenes to concrete Godot 2D node trees (`Polygon2D`, `Line2D`, `ColorRect`, `Label`, `Panel`, instanced subscenes) saved directly in `.tscn` files via `tools/build_scenes.gd`. Keep `data/balance_and_levels.json` as the single source of truth for all runtime balance values (`WorldBuilder._bind_preplaced_world()` binds pre-placed scene nodes to `Config` on `_ready()`).
- **Alternatives:** runtime-only `_draw()` + procedural spawning.
- **Consequences:** every scene (`world.tscn`, `main.tscn`, `baby.tscn`, `limb_rig.tscn`, `title.tscn`, `results.tscn`, `hud.tscn`, `touch_controls.tscn`, and all hazard/room prefabs) is immediately visible and editable in Godot Editor while remaining 100% data-driven at runtime.

## D-016 · Editor addon: Beckett MCP (Lite 1.17.0, MIT) · Accepted · 2026-12-01

- **Context:** the human asked for an MCP link between the AI agent and the Godot editor (run scenes, read logs, inspect the scene tree, take screenshots).
- **Decision:** install `addons/beckett/` from the official Godot Asset Library (asset 5296 → `github.com/beckettlab/beckett-godot-mcp`, commit `a5b710b7`). Enable it in `project.godot` `[editor_plugins]`. It serves MCP on `http://127.0.0.1:8770/mcp` (localhost only); `.mcp.json` points Claude Code at it. Reviewed before install: no outbound network calls, writes only project-local client configs, and only starts subprocesses for Godot/dotnet.
- **Consequences:** the plugin adds a `BeckettRuntime` autoload. That stub stays an empty Node in export templates, and Beckett's export filter strips its other files, so shipped builds are unaffected (smoke test clean). The editor must be open for the server to run. To remove it, disable the plugin, which also removes the autoload, then delete `addons/beckett/`.

## D-017 · Perspective change: 3D third-person view, 45° chase camera (human-approved hard stop) · Accepted · 2026-12-01

- **Context:** the human asked on 2026-12-01 to turn the game into a 3D third-person game seen from 45° above and behind the baby, using premade online assets where possible, and to test it in a local web build. Changing the perspective is an `AGENTS.md §11` hard stop; this request is the human approval.
- **Decision:** keep the 2D gameplay simulation untouched (`baby.world_x` in px + lane index, Area2D overlaps, all MC-xx rules and JSON numbers). `WorldBuilder` hides the 2D world (`visible = false`; physics and logic still run) and binds a presentation-only `View3D` layer (`scenes/view3d/view_3d.tscn`, `scripts/view3d/*`) that reads the sim every frame and never writes back. Mapping: `x_m = x_px / px_per_meter`, `z_m = lane_y_px / lane_step_px × lane_spacing_m` (lane 0 = back wall = −Z, lane 2 = camera side = +Z). `ChaseCamera3D` sits behind the baby, pitched 45° down, yawed 40° toward +Z so W/S still read as up/down on screen (checked by a test). `Baby3D` is built from primitive meshes and mirrors the `LimbRig` public vars (swings, bounce, spin, nod, pose, stage, wobble = sideways roll). All tunables live in the new optional `view_3d` JSON section (`Config.view_3d()`, `view_3d_enabled()`); `enabled: false` frees the layer and shows the 2D game again. Rig pose angles stay as art constants in `baby_3d.gd`, like `LimbRig`.
- **Spec changes:** `ART_AND_UI_DIRECTION.md §1, §3, §4` updated (camera, flat look → low-poly 3D, baby rig). Lanes, inputs, rules and numbers are unchanged.
- **Small choices:** no lintel over doorways and no tall decor on the front side, so nothing stands between the chase camera and the baby. Decor never overlaps the lanes (tested). Lighting energy is kept low (sun 0.45, ambient 0.25, linear tonemap) because the Compatibility renderer washed out the palette at higher values. Hazards gained read-only getters for the view (`CatCrossingHazard.get_lane_y_offset/is_telling/is_crossing`, `RollingBallHazard.get_roll_angle/is_triggered`, `PatrolVacuumHazard.get_direction/is_led_on`, `ZoneHazard.get_bounce_amount`, `StaticBlockHazard.is_telling`). `tests/preview_3d.tscn` is a dev-only harness (excluded from export) that boots straight into a run for Beckett screenshots.
- **Consequences:** the existing 69 tests still pass unchanged; 31 new View3D tests were added. The 2D art nodes are kept (hidden) so the game can switch back by data. Web build pck grows to about 1 MB.

## D-018 · Third-party CC0 3D models: Kenney packs (supersedes D-011's "no external assets" for 3D) · Accepted · 2026-12-01

- **Context:** the human asked to use premade online assets for the 3D conversion.
- **Decision:** use three Kenney packs, all CC0 1.0: Furniture Kit 2.0 (decor, pillows, chair), Cube Pets 2.0 (cat, with `walk`/`idle`), Mini Characters 2.0 (parents, with `idle`/`emote-yes`). Only the models we use were copied to `assets/models/kenney_*/`, each with its `License.txt`; credited in `CREDITS.md`. Models are recentred and scaled at runtime by `ModelFit` (merged AABB → bottom-centre origin, `scale` / `height_m` / `max_extent_m`, `rot_deg` from JSON). Toy blocks, shoes, ball, vacuum, puddle, rug, milk bottle and the baby stay as primitives in the palette.
- **Consequences:** no licence risk, a consistent low-poly look, tiny size (< 1 MB of models). Kenney textures (cat, characters) keep their own colours, so the cat is not exactly palette orange.

## D-019 · Free sideways movement, tap-to-step, two-axis balance, camera straight behind (human-approved hard stop) · Accepted · 2026-12-01

- **Context:** after the 3D conversion the human found the instant 3-lane jumps odd and asked for freer movement where the player must keep balance both side-to-side and front-to-back. Answers given in chat: desktop/web uses WASD or arrows; on phones the left thumb handles forward/back and the right thumb left/right; front-back balance is driven by **speed momentum**; stepping is **tapping W in rhythm** (hands alternate automatically); the camera sits **straight behind** the baby, not from the side/above. This changes the number of lanes and the core inputs (`AGENTS.md §11`); the request is the human approval.
- **Decision:** W/Up/R1/RT/touch STEP = one step tap graded by the unchanged `StepJudge` (side = −last_side). A/D/Left/Right/stick/touch LEFT-RIGHT = held, continuous sideways movement (`LateralModel`, per-stage `lateral_speed`, `movement.*`). S/Down/L1/LT/touch LEAN BACK = held lean-back. `WobbleModel` gains `pitch`/`pitch_vel`/`momentum`: momentum tilts the pitch balance point forward and each step pulls pitch to it, so stopping suddenly at speed topples the baby forward (~2 s), slowing gradually, leaning back or bracing is safe, and leaning back at rest tips it backward. Fall uses the combined tilt. Lanes stay as hazard/pickup **rows**; the baby overlaps every row its width touches, so all hazard code (`occupies_any(get_occupied_lanes())`) is unchanged. Camera: `yaw_deg 0`, `pitch_deg 26`, `distance_m 3.4`.
- **Spec changes:** `MECHANIC_CORE_LOOP.md` MC-01, MC-04 (pitch subsection), MC-07, MC-08 (rewritten as Free Lateral Movement); `AGENTS.md §1` mission line; `GDD_CORE.md` mechanical pillar.
- **Small choices:** touch enum order keeps the ints already saved in `touch_controls.tscn` (pads renamed Step/LeanBack/MoveLeft/MoveRight, ASCII labels to avoid the web glyph issue). A bonk now kicks pitch backward and clears momentum (blocks are in front). Crawl is tuned so a sudden stop never falls. `press_hand(side)` stays as the internal/test entry point; `press_step()` is the player entry. `set_lateral_lane(i)` snaps to a row for respawn helpers/tests. The F1 overlay shows row, lateral y/vel, roll, pitch (+target) and momentum. `tools/balance_check.py` charges ~3 row-widths of sidestep instead of 3 lane changes; its wobble sim is still roll-only, the pitch sims live in `tests/run_tests.gd`. The 2D fallback view (`view_3d.enabled: false`) still works but W/S no longer change rows there.
- **Consequences:** `same_hand` can no longer come from player input (anti-mash `too_fast` still applies). Values were picked with a scripted sim (perfect rhythm 0 falls in all stages; stand/walk sudden stop falls forward; stop + lean back stays up; gradual slow-down stays up) and need a human playtest (`M7-6`).

## D-020 · Remove the 2D view; 3D is the only renderer (human request; supersedes D-011 art, D-015, D-017's 2D fallback) · Accepted · 2026-12-01

- **Context:** the human asked whether the original 2D mode still existed and said to delete it. It did: hidden 2D art nodes in every scene, a `Camera2D`, `RoomDecor` backgrounds, a pre-placed `world.tscn` full of duplicated art nodes (`D-015`), the `view_3d.enabled` switch, and `tools/build_scenes.gd`, which generates all of that.
- **Decision:** keep the gameplay sim (px units, `Area2D` overlaps, `Baby` `Node2D`): it is the game's model, not a view, and replacing it would mean rewriting every mechanic. Remove everything that only drew 2D: `world.tscn` is now empty containers + `Baby` + `View3D`, and `WorldBuilder` always builds from the JSON (the old pre-placed path is gone). Hazard and milk scenes keep only their root `Area2D` + collision shape. Hazard/pickup/event/goal/checkpoint scripts lost their visual sync code (the 3D view's read-only getters stay). `LimbRig` is now a plain `Node` holding animation state; its 2D burst particles were dropped (3D VFX remain `M6-10`). The title screen shows the 3D `Baby3D` in a `SubViewport`, driven by a `LimbRig` via `Baby3D.bind_preview()`. `view_3d` is a required JSON key and `view_3d.enabled` / `Config.view_3d_enabled()` are gone.
- **Deleted files:** `scenes/baby/limb_rig.tscn`, `scenes/world/{room_bedroom,room_hallway,room_kitchen_living,checkpoint,transition_event,goal}.tscn`, `scenes/hazards/{toy_blocks,shoe_pile,chair_legs,pillow_pile,spill_puddle,rug_edge}.tscn`, `scripts/world/{room,room_decor,camera_rig}.gd`, `tools/build_scenes.gd` (+ `.uid` files). Edit `.tscn` files directly (editor or Beckett) from now on.
- **Consequences:** a test now checks the world has no 2D art nodes. The 2D look described by `D-011` no longer exists. Editors that still had a deleted scene open should reload the project.

## D-021 · Hazards collide by their real sideways width, not whole rows · Accepted · 2026-12-01

- **Context:** after `D-019` the baby moves freely sideways, but hazards still "occupied" a whole 70 px row band. A 0.27 m toy-block stack therefore blocked a 0.9 m strip, and the human reported that the colliders still felt one lane wide and took away the freedom of movement.
- **Decision:** every hazard and `pickups.milk_bottle` gets `lateral_width_px`, its sideways footprint (70 px = 0.9 m in 3D). A hazard covers `row_y ± lateral_width_px/2` on each of its rows (the cat uses its current crossing position) and hits when `|baby.y − centre| < lateral_width_px/2 + movement.baby_half_width_px` (`LateralModel.overlaps`, `HazardBase.hits_baby`, `Baby.overlaps_lateral`). Values were measured from the 3D props. Zones and the rug draw their depth from the same value, and a test asserts every prop's drawn width stays within 6 px of its collider. The rug uses 70 px per row, so a multi-row rug is still one continuous strip. While the baby is alongside a static block (past its front face), sliding sideways into it is refused: the block acts as a side wall, with no bonk and no teleport back to the front face. Bonks still come from walking into the front.
- **Consequences:** levels are easier to weave through. Narrow props (toy blocks 22 px, shoes 28 px) are now gaps to steer around, not lanes to leave. If a room becomes too easy, widen props and their `lateral_width_px` together, or add spawns. `get_occupied_lanes()` remains only for the wall assist and the debug overlay.

---

## D-022 · Baby "Bean" is a skinned model posed in code (human request; supersedes the primitive baby of D-017/D-020) · Accepted · 2026-12-01

- **Context:** the human supplied `Bayi.fbx` (53-bone skeleton, no animations, no body texture), asked for baby shirt and trousers, then asked to replace the primitive baby with it.
- **Decision:** ship `assets/models/baby/baby_bean.glb`: the FBX with its stored `Root`/`pelvis` pose and object rotation baked into an upright rest pose, plus a painted 2048 px skin + clothing texture and an eye texture. `Baby3D` keeps its public API and the same `LimbRig` inputs; `_pose_skeleton()` turns the old joint angles into bone pose rotations (A-pose straightened at runtime from the rest positions, torso bend spread over pelvis + 3 spine bones, hips pinned to the `Body` pivot). The model is scaled 0.1874 (about 0.82 m standing) and yawed 90° in `baby_3d.tscn`. Hip heights, wrist, ankle and sitting/fallen arm angles were retuned from screenshots. The gameplay sim and JSON numbers are unchanged.
- **Consequences:** eye-squash facial expressions are gone (the model has no blend shapes or eyelid bones); `LimbRig.expression` is still computed but not drawn. Sweat, bonk stars, Zzz and head nod still give feedback. The primitive hair tuft is gone. Clothes are painted on the skin, so they have no folds or loose volume. Model licence is unconfirmed (`CREDITS.md`).

---

## D-023 · Mama alone waits at the goal, kneeling (human request; supersedes the two-parent goal of MC-13 / D-018) · Accepted · 2026-12-02

- **Context:** the human supplied a low-poly girl model, asked for it to be made stable and to act as the baby's mother, then asked to remove the father (in this story he is out) and to keep the mother clear of the wall because her legs went into it.
- **Decision:** `view_3d.models.mama` is `assets/models/mom/mom.glb` in the middle row; it kneels (`mom_idle`) and reaches for the baby when the goal triggers (`mom_hug`); knees and feet are keyed identically on every frame. The `papa` model and `papa_lane_pos` are gone. The end wall sits `view_3d.end_wall_margin_m` (1.6 m) past the level's end, with a floor and back-wall extension; level length and goal position are unchanged. `goal_light_energy` 2.2 → 1.1. Player-facing text and the results polaroid show Mama only. `parent_call_3/5.wav` (Papa's low register) and their captions are no longer played; the files remain.
- **Consequences:** the audio compass rotates through 4 calls instead of 6. Design docs under `docs/` and the root GDD/TDD still describe two parents. The internal goal id is still `parents_arms`.

---

## D-024 · The milk pickup uses a filled bottle model (human request) · Accepted · 2026-12-02

- **Context:** the human supplied a plain white bottle model, asked for a texture that makes it look filled, then asked to use it in the game.
- **Decision:** `PropFactory.milk_bottle()` fits `view_3d.models.milk_bottle` to `props.milk_height_m` (0.32 m) inside the existing `Body` node, so bobbing, spinning, pickup radius and `lateral_width_px` are unchanged. The glow sphere stays, with alpha 0.35 → 0.22. The milk and solid parts carry a little emission so they stay cream on the side facing away from the sun.
- **Consequences:** the prop is still narrower than its 40 px collider, as the primitive one was. Model licence is unconfirmed (`CREDITS.md`).

---

## D-025 · House mode: per-limb crawl physics, toddler run, isometric house (human request; supersedes D-002, D-019, D-020's chase camera) · Accepted · 2026-12-02

- **Context:** the human drew a floor plan (`../MapLayout.png`: Bean's room → hallway → living room, plus the parents' room and kitchen as side rooms holding golden items) and asked for (1) free, physics-style control in the spirit of "one key per limb" games: each limb controlled separately, tipping over toward the overloaded side while crawling, arms that must keep balance while walking, and a fast, run-like walk; (2) two phases only: crawl from the bedroom to the last third of the hallway, then run into the living room, where Bean calls Mama, she turns around and Bean must reach her; (3) an isometric camera so the player sees which part of the body is off balance; (4) stable rendering for a desktop web build.
- **Decision:**
  - New mode under `scripts/house/` + `scenes/house/house.tscn`, data in `data/house.json` (D-004 style; `Config`'s JSON is untouched). `MainController.start_game()` starts it; the lane world is reachable only through `start_legacy_game()` (old tests) and is loaded lazily.
  - **Crawl (`CrawlSim`):** hold Q / E / A / D to lift left hand / right hand / left knee / right knee; the lifted limb reaches toward the mouse on the floor (clamped to its reach and side), release plants it (a tap still swings for `min_lift_time`). The body follows the planted limbs by a 2D rigid fit plus a spine term toward the hands (steering). Balance = centre of mass vs. the support polygon of the planted limbs; outside it the baby tips that way and falls past `fall_dist`. Diagonal pairs are the stable gait; two limbs on one side, both hands or both knees tip over.
  - **Run (`RunSim`):** tap A / D alternately to stride (same leg twice or too fast kicks the lean), mouse steers, hold Q / E to throw an arm out and pull the lean that way, both to steady (slower). The lean is an inverted pendulum that grows with speed; turning throws it outward; standing still is stable. Running into furniture fast is a bonk.
  - Custom deterministic floor-plane collision (`FloorCollision`, axis-aligned rects) instead of engine physics; sims step at a fixed 120 Hz.
  - Orthographic isometric camera (`IsoCamera`) from the south-east. Visibility through `shaders/world_cutout.gdshader` (discard only, no transparency sorting): walls south/east of the baby's room drop to a stub, room models with baked walls are cut above `front_cut_h` there, and a circle around the view ray through the baby is cut.
  - `BalanceGizmo` draws limb contacts with their keys, the support polygon and the COM (crawl) or a lean ring (run) on the floor. `BabyAvatar` poses `baby_bean.glb` with two-bone arm IK onto the simulated contacts.
  - Energy (stamina) drains per plant/stride/fall and regenerates when idle; empty = short forced rest. Golden Pacifier (parents' room) cuts drain 45 %, Golden Baby Shoes (kitchen) +30 % speed, as on the plan.
  - Mama (`MomNpc`) faces the window; on entering the living room Bean shouts "MAMAA!", she turns, kneels and the hug is the goal → existing results screen.
- **Alternatives:** Jolt ragdoll with joints (unpredictable, hard to keep fair and identical on web); keeping the lane sim under a 3D view (cannot express turns between rooms).
- **Consequences:** the old lane sim, hazards, milk, transition events, 2D HUD and touch pads are unused by the main flow (files kept, legacy tests still pass). No touch controls in house mode (desktop web target). Hazards are not in the house yet. The title's Assist/Touch options are hidden. Room-model licences need confirming (`CREDITS.md`).

## D-026 · Remove the legacy lane mode; house mode is the whole game (human request) · Accepted · 2026-12-02

- **Context:** after D-025 the human was asked whether to delete or keep the old mode's code and answered "Hapus saja" (delete it).
- **Decision:**
  - Deleted: `scripts/{baby,hazards,pickups,world,view3d}`, `scenes/{baby,hazards,pickups,world,view3d,ui}`, the lane HUD, touch pads and debug overlay, `Config` (`scripts/core/config.gd`, autoload) and `data/balance_and_levels.json`, `tests/{run_tests,scene_test_suite,view3d_test_suite,preview_3d}*`, `tools/balance_check.py`. The versions from git commit `b5faf51` (2026-12-01 17:31) can be restored; later uncommitted edits to those files (D-021 widths onward, incl. the D-022 Bean posing in `baby_3d.gd`, D-023 Mama and D-024 milk bottle) were never committed and are gone.
  - `ModelFit` moved to `scripts/house/`. `GameState` keeps only the run (time, falls, bonks, treasures), pause, volume and best time; stars come from `house.json` `scoring` (1 for reaching Mama, +1 for few falls + bonks, +1 for a quick time). `EventBus` has 7 signals. `AudioDirector` lost the distance compass (Mama's voice is played by the level).
  - Title preview = `BabyAvatar` driven by a real `CrawlSim` in a diagonal gait loop. Pause menu = Resume, Volume, Restart, Title. Results show Time, Falls, Bonks and Golden treasures n/2; its stars are drawn as polygons (the default font has no ★/☆/♥, so the web build showed boxes).
  - The button theme moved from `MainController._apply_cozy_theme()` (set on the root window, which never reached Controls under `ScreenHost` or a CanvasLayer, so buttons were grey) to `assets/ui/cozy_theme.tres` as the project theme (`gui/theme/custom`).
- **Alternatives:** keep the old code behind `start_legacy_game()` (dead weight in the web build and in every refactor).
- **Consequences:** supersedes D-002, D-005, D-006, D-007, D-008, D-014, D-019, D-021 for gameplay (they describe the removed mode). Follow-up the same day (human: "Hapus juga"): the assets only the old mode used (Kenney Cube Pets / Mini Characters, the milk bottle model, 9 unused Kenney furniture models, 11 unused SFX) and the `docs/` design docs were deleted too; `tools/generate_audio.py` now only makes the sounds in use. `house_tests.gd` (42) is the only test suite.

## D-027 · Floor collision: nothing sinks into the floor (human request) · Accepted · 2026-12-02

- **Context:** the human asked for floor colliders so Bean and other objects never go into the ground. Measured with CPU skinning of the real mesh, before the fix: crawling toes 9 cm under the floor, a face-plant put the head 29 cm under, run strides / run falls 13–14 cm, Mama's knees 3 cm in her kneel and hug animations; crawling hands and knees also sat 4–5 cm too low. The room dioramas have rugs (1–2 cm), and some raised furniture parts (sofa end, sofa arm, a bench in the parents' room) had no collider at all.
- **Decision:** the game keeps its own floor-plane sims (no engine physics, D-025); "colliding with the floor" is solved for the visible models.
  - `FloorContact` = floor collider built from a model's own mesh: per-bone rigid clusters, each reduced to a simplified convex hull (~20 × 32 points for Bean). `lowest_y()` finds the lowest point of the posed mesh within ~3 mm (always on the safe side), ~0.09 ms per call.
  - `BabyAvatar`: after every pose the body is lifted by any penetration (`ground_lift`); a fallen body also settles down onto the floor. Crawl contact heights are data (`avatar.hand_contact_h`, `knee_contact_h`, `crawl_hip_h`, `crawl_chest_h`, `shin_rise`, `toe_rise`, `crawl_fall_pitch/roll`), calibrated so hands and knees touch the floor (2–5 mm) with almost no lift; shins lie flat and the toes point back.
  - `MomNpc`: her animated model is shifted every frame so its lowest point rests on the floor.
  - `FloorMap`: floor height grid (4 cm) rasterised from all room geometry. Surfaces up to `floor.step_max_m` (5 cm: rugs, mats, the run tape) are floor that Bean, Mama and the golden items stand on; higher geometry that no hand-placed collider covers becomes extra colliders (90 rects).
  - Building the hulls and the map is slow (~4.5 s native), so `tools/bake_floor.gd` writes `data/floor_bake.res`; `HouseBuilder` / `FloorContact.for_model()` use it when its layout hash / vertex counts match and fall back to building at runtime (with a warning) otherwise. A test fails when the bake is stale.
  - `FloorCollision` got a 0.5 m bucket grid (broadphase); a crawl step went from ~380 µs to ~140 µs despite the extra colliders.
- **Alternatives:** Jolt/engine physics colliders (would not drive our custom sims and adds web cost); per-vertex CPU skinning every frame (15.6k vertices, too slow for web); hand-tuned per-pose offsets only (breaks on the next pose change).
- **Consequences:** after changing rooms, props, doors, walls, the `floor` settings or the baby / Mama models, re-run `godot --headless --path . -s res://tools/bake_floor.gd`. Tests: `house_tests.gd` 56 (14 floor checks, incl. an exact-mesh comparison and a sweep over every pose).

## D-028 · Bean's room becomes a nursery (human request) · Accepted · 2026-12-02

- **Context:** the human asked for Bean's room to look like a baby room rather than a basic bedroom. It had a single bed, a round rug, a bookcase, a floor lamp, a box, a pillow and a bear from the Kenney kit. The kit has no crib or changing table, and the candidate models in `../AssetTransit/` were a dark pirate-style toy chest and an 850 KB milk bottle.
- **Decision:** the nursery props are procedural (`scripts/house/nursery_kit.gd`). A prop in `data/house.json` names a `"kit"` instead of a `"model"`.
  - Kits: crib with slats, an under-crib drawer, a small teddy and a turning mobile (`Spinner`); changing table with pastel drawers, pad, nappies and a bottle; rocking chair; toy chest; low toy shelf (bins, books, a teddy, star night light); sitting teddy; 3 × 3 foam play mat with shape insets (2 cm, so it counts as floor); letter blocks; ring stacker; ball.
  - Wall kits (`"wall": true`, lifted with `"y"`): bunting, `BEAN` name plaques, picture frames, cloud / star / moon / heart decals.
  - Each kit merges its primitives into one mesh per colour (no textures; 50 ms to build all 19). Kits use the cutaway shader directly, and wall kits share the walls' cut, so they drop with the walls when Bean is in the hallway.
  - Room `"wall_paint"`: baseboard, pink wainscot, white chair rail and sky-blue upper wall as thin wall-mode panels on the inner faces of all four walls (door gaps kept). Floor: light wood.
  - Layout: the crib against the hallway wall (with `BEAN` above it), the toy shelf and toy chest in the corner left of the door, the changing table and frames on the west wall, the rocker in the south-west corner, and the play mat under Bean's start. Only low toys sit near the camera-side walls (tall items there show their backs). The way to the door stays clear.
  - Small toys have no hand-placed collider; `FloorMap` makes them solid (99 auto colliders now).
- **Alternatives:** Kenney models (no crib or changing table; the bed reads as a grown-up room); the AssetTransit toy chest and bottle (wrong style, unconfirmed licence, size); modelling GLBs in Blender (heavier, harder to tune than data).
- **Consequences:** the floor was re-baked. `tests/house_tests.gd`: 60 (4 nursery checks: shapes, kits, start on the mat, clear way to the door). `tests/house_capture.gd -- <dir> room` shoots the room. The bed, round rug, bear, bookcase, floor lamp, open box and pillow models are no longer used.

## D-029 · Controls go anywhere: pivot turns, full gamepad and keyboard aim, call Mama, controller-ready menus (human request, update plan phase 1) · Accepted · 2026-12-02

- **Context:** the human's 5-part update plan, phase 1. Measured before the change (diagonal gait, aim held 2 m away): a 90° turn reached only 60° after 10 s, and an aim straight behind never turned Bean at all; he crawled backwards 2.6 m while facing forward. Cause: `CrawlSim.limb_target()` keeps hands ahead of the body and each limb on its own side, so an aim behind Bean can only make him crab or back up. Input: the stick was read from device 0 only (left stick), a released stick left `aim` on its last floor point (Bean turned back once he passed it), L2 / R2 were InputMap axis events with Godot's 0.5 deadzone (browser jitter around 0.5 fired two presses, which counted as a `same_leg` stride), `call_mom` was bound but did nothing, and Godot's `ui_accept` / `ui_cancel` have no gamepad buttons, so no menu worked with a controller.
- **Decision:**
  - **Pivot steering** (`crawl.pivot_*`): when the aim is more than `pivot_min_deg` (30°) off the heading, each lifted limb steps to its neutral spot on a virtual body turned by up to `pivot_step_deg` (40°) about a point halfway along the body, and keeps doing so until within `pivot_exit_deg` (6°). The same reach and side clamps apply, in the turned frame. The body then turns through the normal Procrustes fit, and tipping still comes only from the COM against the support polygon of the planted limbs: bad lifts still tip while pivoting. Past `pivot_latch_deg` (150°) the turn side is latched, so it never flip-flops near 180°. Result: 90° in about 3 s, 180° in about 3 s, 0 falls, and Bean then crawls forward the new way.
  - **`HouseInput`** (`scripts/house/house_input.gd`, data in `gamepad`): aims with the left or right stick of any connected controller (the strongest wins; radial dead zone) or with the new `aim_*` actions (arrows, IJKL, D-pad). Real mouse motion (≥ 2 px) hands aim to the mouse. With no stick, no aim key and no mouse in charge, aim is `aim_forward_m` straight ahead. The triggers use hysteresis (press ≥ 0.55, release ≤ 0.30) and are no longer in the InputMap. Controllers that report L2 / R2 as digital reach Godot as axis 0 / 1 and pass the same gate. Godot 4 has no L2 / R2 button index, so "digital triggers" means this path. Tests feed raw values through `feed()` (the engine path is `poll()`).
  - **`InputDevice` autoload:** the last used device (keys / mouse vs gamepad; resting stick noise and mouse jiggle ignored) and the connected controller count. `prompts` in `data/house.json` holds the button names per device. The HUD help, the balance gizmo letters (Q/E/A/D ↔ LB/RB/LT/RT) and the title controls card switch live. The HUD shows a drawn gamepad badge (`GamepadBadge`, polygons, no glyphs) while a controller is connected; it is lit when the controller is the active device.
  - **Call Mama** (`call_mom`, Space / A): Bean's bubble plus a giggle, a cooldown, then Mama's voice and a caption hint for the room Bean is in, plus a floor arrow toward that room's exit (or toward Mama) for `arrow_sec`. All in `call_mom` in the JSON.
  - **Menus:** `ui_input` adds gamepad A to `ui_accept` and B to `ui_cancel` (the built-in keys stay). Title focuses Play, the pause menu focuses Resume and closes on B / Esc / P / Start, results focus Play Again and B goes to the title. `UiFocus.grab_later` focuses only nodes still in the tree. Resuming releases focus, so Space / A call Mama instead of pressing a hidden button. `pause` also has P.
  - `HouseLevel.aim_override` lets scripted runs (`tests/house_capture.gd`) fix the aim, since live input now sets it every frame.
- **Alternatives:** a pure yaw torque toward the aim (turns without the limbs moving: feet slide, which breaks the "every motion is a limb" rule); keeping L2 / R2 in the InputMap with a higher deadzone (no hysteresis: still double-fires near the threshold); one global input autoload for everything (harder to test than a RefCounted fed raw dictionaries).
- **Consequences:** tests 60 → 114 (pivot turns ±90 / 180 with the facing checked, latch, balance rules while pivoting, hysteresis, jittery-trigger single stride plus an old-path control, multi-pad sticks, aim fallback, mouse takeover, keyboard aim, device classify, prompts, bindings, controller badge, call Mama with Mama's answer, pause / results / title focus and B navigation). A mutation run without pivot or hysteresis fails 7 of them. Real controllers in real browsers are untested (no hardware here). Some browsers do not let gamepad input unlock web audio, so the first click or key press may still be needed for sound.

## D-030 · Mochi the cat, milk bottles and a rebalance (human request, update plan phase 2) · Accepted · 2026-12-02

- **Context:** phase 2 of the human's plan: a cat hazard from `../AssetTransit/cat_rigged.glb`, an optional milk pickup (`botol_susu.glb`), softer exhaustion, the coat rack out of the way, scoring that does not punish golden-item detours, and a cleanup for the fake best time that old test runs left in `user://save.cfg`.
- **Decision:**
  - **Model:** `assets/models/cat/cat.glb` (unchanged copy). It has 35 bones and one usable animation, `Armature|ArmatureAction`, a 1.5 s gallop facing +X. Its bind pose is Z-up, so `ModelFit`'s rest-pose bounds would put it about 15 cm off centre. `ModelFit.posed_aabb()` (CPU skinning of the current pose) fits it instead, to `length_m` 0.75 nose to tail. It has no texture: `shaders/cat_coat.gdshader` paints a ginger back, a cream belly and faint tabby stripes from the skinned world normal (diffuse_lambert / specular_disabled like `world_cutout`; WebGL2-safe). Grounding follows the D-027 pattern: a `FloorContact` from the bake (`tools/bake_floor.gd` now bakes the cat too), shifted every frame so the lowest paw rests on the floor (measured within 3 mm while walking).
  - **Patrol** (`CatNpc`, `hazards.cat`): `path` (world points) walked back and forth, crossing the hallway from the kitchen into the parents' room, so it cuts across Bean's crawl route. It dashes at `speed_mps` 0.9 (the gallop at 0.55 m/s looked like a slow-motion leap) and rests `pause_sec` 2.2 at each end; the gallop plays at `speed / anim_ref_speed_mps`, a standing frame while resting. HouseLevel steps it in the fixed 120 Hz sim (deterministic, testable).
  - **Hit:** Bean's body (crawl: pelvis + chest; run: pelvis) within `hit_radius_m` + Bean's body radius of the cat's spine (`pos ± body_half_len_m`). Bean is knocked over away from the cat (`CrawlSim.knock_over` / `RunSim.knock_over`; it counts as a fall, a mishap), loses `stamina_cost` 12 on top of the fall cost, is immune for `immune_sec` 3, and gets the "Mochi bumped into Bean!" caption (knock falls are tagged so the plain fall caption does not replace it). Also a hiss, `GameState.cat_bumps`, and `EventBus.cat_bumped(count)` for achievements (phase 3). The cat scampers on for `flee_sec`, but it always rests at a path end, so it never runs straight back into Bean. A meow (synthesized, `tools/generate_audio.py`) plays when Bean is within `meow_radius_m` (cooldown `meow_cooldown_sec`).
  - **Milk** (`pickups.milk`): `assets/models/milk/milk_bottle.glb`, one bottle in the hallway and one in the kitchen. Touching one gives +35 energy, ends an exhausted rest early and counts in `GameState.milk`.
  - **Rebalance:** `stamina.exhausted_refill` 45 → 65, `exhausted_rest` 2.8 → 2.0. The coat rack moved from the hallway at [8.1, 0.25] (in the way when turning west out of Bean's door) to the dead end east of the door, [10.55, 0.25]; the floor was re-baked. `scoring.golden_time_bonus_sec` 20 and `golden_mishap_bonus` 1 per golden item found (`GameState.compute_stars(..., treasures)`, `time_limit()`).
  - **Save cleanup:** best times under `scoring.min_valid_best_time_sec` (3 s) are dropped on load (and the save rewritten) and are never recorded.
- **Alternatives:** a hallway-long patrol (same direction as Bean: the hit is just a head-on, without the timing choice); a slow walk (needs a walk cycle the model does not have); procedural paws instead of the gallop (much more work for a background hazard); Godot physics for the hit (the sims are custom floor-plane physics, so a distance check fits them).
- **Consequences:** tests 114 → 153 (patrol ping-pong, rests, no teleport, spine distance, scamper and rest at the end, knock-over both phases, golden scoring bonuses, rebalance values, model length and facing, paws on the floor while walking, path clear of furniture and crossing the hallway, bump: fall + signal + stamina + caption + immunity, milk: placement, rest ended, energy, one-shot, 2 s rest refills to 65, coat rack clear of the turn, best-time cleanup, cat contact in the bake). A mutation run (old coat rack, no hit, no golden bonus, old refill) fails 11 of them. Cat and milk model licences are unconfirmed (`CREDITS.md`).

## D-031 · Five achievements, toast notification and gallery (human request, update plan phase 3) · Accepted · 2026-12-02

- **Context:** phase 3 of the human's plan: 5 achievements tracked and saved in `GameState` (`user://save.cfg`), an `EventBus.achievement_unlocked(id)` signal, and a toast that shows no unicode glyphs (the web build has no fallback font).
- **Decision:**
  - **Data:** `achievements` in `data/house.json`, in display order: `coming_mommy` "I'm Coming Mommy!" (enter the hallway), `oh_shiny` "Oh Shiny!" (every golden item in one run), `bed_time` "Who Wants A Bed Time?" (energy hits 0), `mama` "Ma..ma!" (reach Mama), `aw` "Aw!" (Mochi bumps Bean). Each has a title, a description and an icon kind. All ASCII (tested).
  - **Tracking in `GameState`** from gameplay signals, never from UI: `room_entered` (the achievement's `room`, only during a run), the new `EventBus.treasure_found(key, found, total)` (HouseLevel `_collect`), the new `EventBus.exhausted()` (HouseLevel `_spend` at 0), `goal_reached` and `cat_bumped`. `unlock(id)` saves at once and emits `achievement_unlocked` only the first time. Unknown ids are ignored, and ids in the save that no longer exist are dropped on load. Saved as `[achievements] id = unix time` next to stats and settings; `_save_settings` writes the whole file, so everything persistent goes through `GameState` (one writer). `save_path` can point at a scratch file for tests.
  - **Toast (`AchievementToast`, created by `MainController`):** a cream card with the drawn badge, "Achievement unlocked!" and the title. It slides in from the right under the treasures panel (`achievement_toast.top_px`), holds `hold_sec`, slides out, and queues several unlocks. Layer 20, above the HUD and pause menu, and it runs while paused. Sound: `event_complete` pitched up.
  - **Badges (`AchievementIcon`):** polygons and circles only (door, sparkle, crescent moon, heart, paw); locked ones are grey. The crescent is computed from the two circles' intersection, so it is always a valid simple polygon (tested).
  - **Gallery (`AchievementsPanel`):** a modal listing every achievement (lit or greyed) with an "x / 5" header and a focused Close button. B / Esc closes it and focus returns to the opener. It is reachable now from an "Achievements" button on the title; the phase 4 main menu will reuse it.
- **Alternatives:** a separate `Achievements` autoload with its own `ConfigFile` (two writers to one save file overwrite each other's sections); unlock checks in `HouseLevel` (ties the logic to one scene; signals keep it testable and reusable); emoji or icon-font badges (blank boxes on the web).
- **Consequences:** tests 153 → 177 (definitions and ASCII, crescent validity, each of the 5 unlocks through the real gameplay path, once-only signal, unknown ids, save round trip in a scratch file with stale ids dropped, toast shown + queued + layer / pause, gallery opens with 5 rows lit and the count, Close focused, B closes, focus returns). A mutation run without the `exhausted` / `treasure_found` emits fails 7. Known: the title's controls card overlaps the live Bean preview (the RUN line grew in D-029); phase 4 rebuilds the title.

---

## D-032 · Main menu over a live nursery, How to Play slides, HUD pause button (human request, update plan phase 4) · Accepted · 2026-12-02

- **Context:** phase 4 of the human's plan: a real main menu (Play, How to Play, Achievements, Settings with volume and Reset Save Data, Credits) over a 3D nursery with Bean crawling, a 4-slide tutorial with clear diagrams (shown before the first run, and from the menu and the pause menu), a clickable pause button in the HUD and How to Play in the pause menu. Everything must work with mouse, keyboard and gamepad, and use no emoji / icon font (web build).
- **Decision:**
  - **Backdrop:** `TitleScreen` builds Bean's room for real in a full-screen `SubViewport` (`own_world_3d`): `HouseBuilder.build_single_room` (one room plus `extra_walls` ["N"], which the corridor normally draws; colliders + the baked floor map), `HouseBuilder.build_lighting` (moved out of `HouseLevel`, both use it), the `IsoCamera` with `h_offset` so the room sits right of the menu card, and the D-025 cutaway every frame. Bean runs on the real `CrawlSim` at 120 Hz with a diagonal gait toward `main_menu.wander_points`. Numbers in `main_menu`. The old controls card (it covered the Bean preview) is gone; the slides teach the controls and a small hint line shows the menu buttons of the current device.
  - **Modals:** a `ModalPanel` base (dim backdrop, cream card, title / content / footer, `open()` focuses `first_focus`, B / Esc or Close emits `closed`, runs while paused). `AchievementsPanel` now extends it (same API). `SettingsPanel`: volume slider (focused first, D-pad left / right) and Reset Save Data with a confirmation where Cancel has the focus and B backs out of the question first. `GameState.reset_save()` clears best time, achievements and the tutorial flag and keeps the volume (one writer, D-031). `CreditsPanel` lists `credits.lines` (ASCII, from `../Credits.txt` + Kenney + Godot). Every opener gets the focus back on close; the menu's focus wraps (Credits <-> Play).
  - **Tutorial (`TutorialPopup` + `TutorialArt`):** 4 slides from `tutorial.slides` (title, `art`, text with `{limb_lh}`-style tokens filled from `InputDevice.labels()`, so keyboard and gamepad names both read right). Diagrams are animated polygons: crawl (crossing pairs lift in turn with key chips, the holding diagonal drawn bold; a same-side lift tipping over with a red cross), turn (heading follows a moving aim cursor, curved arrow; a pulsing golden pacifier with the real `golden_time_bonus_sec`), run (alternating strides, arm out to lean, balance ring with the drifting dot), care (energy bar drained and refilled by a milk bottle; Mochi walking; "Mama?" bubble with the call button). Prev / Next ("Let's go!" on the last) / Close, page dots, page up / down flips. Layer 25 (above pause menu and toast).
  - **First run:** `GameState.tutorial_seen` (saved under `[settings]`). Play opens the slides when it is false and starts the run when they close; closing them from anywhere marks them seen.
  - **Pause:** `HouseHud.pause_btn` "|| Pause" top-right (treasures panel moved under it, toast `top_px` 128 → 180), `FOCUS_NONE` so Space / A keep calling Mama, pressed → `GameState.toggle_pause()`. `PauseMenu` gains How to Play (opens its own `TutorialPopup`); while the slides are up, Start / Esc / P do not resume underneath, B closes the slides and focus returns to How to Play.
- **Alternatives:** a pre-rendered screenshot as the menu background (no live Bean, stale when the room changes); building the whole house behind the menu (slower to start, only one room is seen); a scene file per modal (the code-built cards share one style and stay small); slide images (PNG text does not follow the device prompts, and drawn diagrams scale crisply).
- **Consequences:** tests 177 → 225 (menu data, wander points inside the room, tutorial tokens resolve for both devices and are ASCII, credits / settings text; menu buttons and wrap-around focus, live 3D room, Bean wanders 12 s without falling or leaving the room; settings volume, confirm / back out / reset / volume kept, tutorial flag save round trip; credits list and focus; tutorial pages, Prev disabled on page 1, page down, Let's go! closes, focus returns; first Play shows the slides before the run and starts it on close; HUD pause button position / no focus / opens the menu; pause How to Play above the menu, Start ignored under it, B returns). Mutation runs: 9 mutants all caught (1 after hardening the first-play check, which crashed instead of failing).

## D-033 · Update plan close-out: end-to-end controller tests, harness count check, Web build check (human request, update plan phase 5) · Accepted · 2026-12-02

- **Context:** phase 5 of the human's plan: tests for turning, gamepad hysteresis / aim fallback, the cat, the 5 achievements and UI navigation; bake if needed; every test and the headless smoke green; docs. Most of the list was already covered by D-029 … D-032; two gaps showed up: menu navigation was only tested by calling functions directly, and a script error inside a flow-test block silently skips the rest of that block (seen in D-032's mutation run).
- **Decision:**
  - **Controller events end to end:** `_pad_tap()` pushes `InputEventJoypadButton` press + release through `root.push_input`, the path a real pad takes (GUI focus, then `_unhandled_input`). Covered: D-pad up / down with wrap-around in the menu, A opens a panel, the panel has focus, B closes it and focus returns, A flips a slide, D-pad right Next → Close, A closes the slides, Start pauses a run, Resume focused, D-pad down reaches How to Play, B resumes.
  - **Harness count:** `EXPECTED_TESTS` (242) is checked in `_finish()`, so a crashed block fails the run instead of shrinking it. Update the constant when tests change.
  - **Frame-rate independence:** the Mama-hint check watches every frame for the arrow (it lasts `arrow_sec` of real time) instead of sampling it at frame 260, which failed once on a busy machine.
  - **Bake:** `tools/bake_floor.gd` re-run; the output is byte-identical (layout unchanged since D-030), so no data change.
  - **Web:** export preset "Web" (no threads) to `build/web/`; served on 127.0.0.1 and opened in a browser: WebGL 2 Compatibility renderer, main menu with the live nursery, slides drawn, mouse click and keyboard navigation work, no console errors. A string scan finds no emoji; the only non-ASCII text is `·` on the results screen (Latin-1, in Godot's embedded default font).
- **Alternatives:** `Input.parse_input_event` (goes through the input singleton and is processed later, so the checks would need extra frames); counting tests per stage (more bookkeeping for the same guarantee).
- **Consequences:** tests 225 → 243, green three runs in a row; a mutant that renames a field used by a test now fails on the count (ran 239 / 242). Known: gameplay in the browser was not reached in this check (the browser pane was hidden, which stops the page's frame loop); real controllers in real browsers remain untested.

## Tuning Log (one line per change)

Format: `YYYY-MM-DD · key · old → new · reason`

- 2026-12-01 · initial values from design sim · — · starting point (see `GDD_CORE.md §9`)
- 2026-12-01 · hazards.*.lateral_width_px, pickups.milk_bottle.lateral_width_px · whole row (70) → toy 22 / shoe 28 / chair 48 / pillow 46 / puddle 58 / rug 70 / ball 30 / vacuum 32 / cat 30 / milk 40 · D-021 real sideways footprints
- 2026-12-01 · view_3d.lighting.sun_energy / ambient_energy · 1.1 / 0.65 → 0.45 / 0.25 · Compatibility renderer washed out the palette (Beckett screenshots)
- 2026-12-01 · view_3d.camera.distance_m · 4.6 → 3.6 · baby too small on screen
- 2026-12-01 · view_3d.models.chair max_extent_m / chair_legs rot · 0.78 / 90° → 0.62 / −90° · chairs hid the parents and read as ladders
- 2026-12-01 · view_3d.models.mama/papa height_m · 1.5 / 1.6 → 1.25 / 1.35 · chibi parents filled the screen at the goal
- 2026-12-01 · view_3d.camera pitch/yaw/distance/look_ahead/target_height/lane_follow · 45/40/3.6/1.4/0.35/0.5 → 26/0/3.4/0.9/0.35/0.85 · camera straight behind the baby (D-019); baby was cut off at the bottom at 22°/3.0 m
- 2026-12-02 · view_3d.lighting.goal_light_energy · 2.2 → 1.1 · close lamp made Mama's hair cards flash tan and washed out the floor
- 2026-12-02 · view_3d.end_wall_margin_m · none → 1.6 · the kneeling Mama's feet went into the end wall
- 2026-12-02 · house.json scoring · none → max_mishaps 3, max_time_sec 120 · D-026 stars for house mode (guess; tune after playtests)
- 2026-12-02 · avatar.crawl_hip_h / crawl_chest_h · 0.24 / 0.29 → 0.32 / 0.37 · D-027 knees and hands sank 4–5 cm into the floor
- 2026-12-02 · avatar.hand_contact_h / knee_contact_h (new; were 0.035 / 0.045 in code) · → 0.081 / 0.075 · D-027 calibrated so the mesh touches the floor
- 2026-12-02 · avatar.shin_rise / toe_rise (new) · toes pointed down → 0.05 / 0.35 · D-027 toes dug 9 cm into the floor
- 2026-12-02 · avatar.crawl_fall_pitch / crawl_fall_roll (new; were 1.35 in code) · → 0.5 / 1.2 · D-027 face-plant turned into a headstand once the floor held the head
- 2026-12-02 · floor.cell_m / step_max_m / max_h_m (new) · → 0.04 / 0.05 / 0.6 · D-027 floor height map
- 2026-12-02 · rooms.baby_room floor_color · #BFE3F5 → #F0E4D3 · D-028 nursery: light wood floor under pastel walls (blue read grey and the first wood tone read peach under the warm light)
- 2026-12-02 · crawl.pivot_min_deg / pivot_exit_deg / pivot_step_deg / pivot_fwd_frac / pivot_fwd_keep / pivot_latch_deg (new) · → 30 / 6 / 40 / 0.5 / 0.5 / 150 · D-029 sharp turns
- 2026-12-02 · gamepad.* (new) · → trigger_press 0.55, trigger_release 0.30, stick_dead_zone 0.3, aim_stick_dist_m 2.0, aim_forward_m 1.5, mouse_min_move_px 2 · D-029 (aim distances were 2.0 / 1.5 in code)
- 2026-12-02 · input.pause keys · Escape → Escape, P · D-029
- 2026-12-02 · call_mom.* (new) · → cooldown 3 s, bubble 0.9 s, reply after 0.95 s, arrow 2.4 s / 0.9 m · D-029 (bubble shortened so it is gone before Mama's caption)
- 2026-12-02 · stamina.exhausted_refill / exhausted_rest · 45 / 2.8 → 65 / 2.0 · D-030 softer exhaustion (human request)
- 2026-12-02 · rooms.corridor coatRackStanding pos · [8.1, 0.25] → [10.55, 0.25] · D-030 out of the turn from Bean's door; floor re-baked
- 2026-12-02 · scoring.golden_time_bonus_sec / golden_mishap_bonus / min_valid_best_time_sec (new) · → 20 / 1 / 3.0 · D-030
- 2026-12-02 · hazards.cat.* (new) · → speed 0.9 m/s, pause 2.2 s, hit 0.14 m, stamina 12, immune 3 s, meow radius 1.6 m · D-030 (speed was 0.55 / pause 1.6 in the first try: slow-motion gallop)
- 2026-12-02 · pickups.milk.* (new) · → +35 energy, radius 0.38 m, hallway + kitchen · D-030
- 2026-12-02 · achievement_toast.* (new) · → slide 0.35 s, hold 2.8 s, top 128 px · D-031
- 2026-12-02 · achievement_toast.top_px · 128 → 180 · D-032 under the treasures panel, which moved below the new pause button
- 2026-12-02 · main_menu.* (new) · → baby room, camera 5.0 m, view shift 0.3, 5 wander points, gait 0.24 / 0.14 s · D-032 (camera 4.6 m cut off the top of the walls)
