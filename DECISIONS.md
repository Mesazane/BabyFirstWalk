# DECISIONS.md — Architecture & Design Decision Log

> Append-only. New entries at the bottom. Format: **ID · Title · Status · Date**, then Context → Decision → Alternatives → Consequences. Reverse a decision by adding a new entry that supersedes it (never delete).
> Tuning changes to `balance_and_levels.json` get a one-line entry in the **Tuning Log** at the end.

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

## Tuning Log (one line per change)

Format: `YYYY-MM-DD · key · old → new · reason`

- 2026-12-01 · initial values from design sim · — · starting point (see `GDD_CORE.md §9`)
- 2026-12-01 · hazards.*.lateral_width_px, pickups.milk_bottle.lateral_width_px · whole row (70) → toy 22 / shoe 28 / chair 48 / pillow 46 / puddle 58 / rug 70 / ball 30 / vacuum 32 / cat 30 / milk 40 · D-021 real sideways footprints
- 2026-12-01 · view_3d.lighting.sun_energy / ambient_energy · 1.1 / 0.65 → 0.45 / 0.25 · Compatibility renderer washed out the palette (Beckett screenshots)
- 2026-12-01 · view_3d.camera.distance_m · 4.6 → 3.6 · baby too small on screen
- 2026-12-01 · view_3d.models.chair max_extent_m / chair_legs rot · 0.78 / 90° → 0.62 / −90° · chairs hid the parents and read as ladders
- 2026-12-01 · view_3d.models.mama/papa height_m · 1.5 / 1.6 → 1.25 / 1.35 · chibi parents filled the screen at the goal
- 2026-12-01 · view_3d.camera pitch/yaw/distance/look_ahead/target_height/lane_follow · 45/40/3.6/1.4/0.35/0.5 → 26/0/3.4/0.9/0.35/0.85 · camera straight behind the baby (D-019); baby was cut off at the bottom at 22°/3.0 m
