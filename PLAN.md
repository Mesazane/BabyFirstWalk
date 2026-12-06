# PLAN.md — Baby First Step

> **How to use:** work milestones in order. Tick `[x]` when done and update `STATE.md`. A *block* ≈ one focused work session (~3–4 h of agent+human time). M0–M7 task IDs referred to the lane-mode spec (`docs/`, removed in D-026); house mode is tracked in M8 and `DECISIONS.md` D-025+.
> **Hard checkpoint:** **First Playable (end of M3)** — the whole route can be completed with grey-box art. If M3 is not done by the halfway point of the jam, apply the cut order immediately.

## Time-box Presets (pick one and write it in STATE.md)

| Jam length | Blocks available | Strategy |
|---|---|---|
| ≤ 48 h | ~6 | Merge M0+M1; M4 art = shapes only; skip Should items except cat |
| 72 h | ~9 | Full plan; M4 + M5 compressed to 2 blocks |
| ≥ 1 week | 12+ | Full plan + Should/Could items |

## Cut Order (first cut → last)

pacifier → subtitles → assist mode → rug edge → cat → chair legs → rolling ball → combo visuals → audio low-pass.
**Never cut:** lanes, energy/milk, wobble, vacuum, puddle, pull-up/let-go events, goal.

---

## M0 — Bootstrap (≈ 0.5 block)

Goal: project runs, data loads, input mapped, empty world.

- [x] M0-1 Create Godot project at repo root (`project.godot`, 1280×720, `canvas_items`, Compatibility renderer); record Godot version in `STATE.md`.
- [x] M0-2 Create folder skeleton from `TECH_STACK.md §2`; `.gitignore` for `.godot/`, `build/`.
- [x] M0-3 `Config` autoload: loads JSON, typed accessors, validation checklist (`TECH_STACK.md §7`), fails loudly.
- [x] M0-4 `EventBus`, `GameState` autoloads (signals declared, state & stats managed).
- [x] M0-5 InputMap actions from `input.*` (MC-01), echo ignoring helper.
- [x] M0-6 `main.tscn` with Title → World switch; world shows 3 lane strips and baby.
- [x] M0-7 `tests/run_tests.gd` runner + first test (Config loads, validation passes).
- [x] M0-8 Export preset "Web" (plus Android & iOS presets) with `*.json` included in `export_presets.cfg`. *(Live browser export test requires Godot export templates — see README).*
- [x] M0-9 Decide art sourcing (`ART_AND_UI_DIRECTION.md §10`) → DECISIONS (`D-011`).

**Accept:** headless smoke test clean; `Config` prints `schema_version`; AT-01.

## M1 — Core Feel (≈ 1.5 blocks) — *the game lives or dies here*

Goal: stepping, wobble, falling and energy feel right in a flat grey-box room (lane 1 only).

- [x] M1-1 `StepJudge` + unit tests (MC-02, AT-02, AT-03).
- [x] M1-2 Step execution & movement tween (MC-03, AT-04).
- [x] M1-3 `WobbleModel` + unit tests incl. scripted rhythm sims (MC-04, AT-05/06/07 vs reference table).
- [x] M1-4 Fall & stun (MC-05).
- [x] M1-5 `EnergyModel`, drain, Sleepy (MC-07).
- [x] M1-6 Brace (MC-06).
- [x] M1-7 Procedural limb rig (`LimbRig`) + tilt from wobble + debug overlay (`F1`, §5 of mechanic doc).
- [x] M1-8 Verified 60 s perfect rhythm per stage = 0 falls; mashing punishes via headless sims (`AT-05..07`).

**Accept:** AT-01…AT-07 pass.

## M2 — Lanes & Hazards (≈ 1.5 blocks)

- [x] M2-1 Lane switching + z-sort + shadows (MC-08, AT-08).
- [x] M2-2 `HazardBase` + `static_block` (toy_blocks, shoe_pile, chair_legs) + bonk (MC-09, AT-09/10).
- [x] M2-3 Zones: pillow_pile, spill_puddle, rug_edge.
- [x] M2-4 Milk bottle + pickup logic (MC-10).
- [x] M2-5 Robot vacuum patrol + spin-out (AT-11).
- [x] M2-6 Rolling ball.
- [x] M2-7 Cat crossing (*Should*).
- [x] M2-8 Hazard tells (sounds/visual cues) and post-hit invulnerability.

**Accept:** AT-09…AT-11; each hazard readable with a tell ≥ 1.2 s.

## M3 — World & Flow → **First Playable** (≈ 1.5 blocks)

- [x] M3-1 `WorldBuilder` builds 3 rooms from JSON (room-local x → world x).
- [x] M3-2 Camera rig: follow + look-ahead + limits + shake.
- [x] M3-3 Transition events: pull-up & let-go (MC-11, AT-13).
- [x] M3-4 Stage switching via events (crawl → stand → walk), wall assist in hallway.
- [x] M3-5 Checkpoints, Sleepy → respawn, retries (MC-12, AT-14).
- [x] M3-6 Goal + hug animation + results screen + stars (MC-13, AT-15).
- [x] M3-7 Title screen, pause, restart, "click to start", plus automatic mobile touch controls (`D-014`).
- [x] M3-8 **Web export test in a real browser** — 3D build exported, served from `build/web` on localhost:8060 and checked in the Claude built-in browser (title → start → steps → lane change, no console errors). Re-check in desktop Chrome/Firefox during M5-5.
- [ ] M3-9 Friend playtest ×3 (human playtesting).

## M4 — Juice, Art, Audio, UI (≈ 2 blocks)

- [x] M4-1 HUD: milk energy bottle, combo, wobble vignette, prompts, room toasts (`ART_AND_UI §7`).
- [x] M4-2 Flat paper-cutout vector art pass (`D-011`), room backgrounds (`RoomDecor`), parents (`GoalNode`).
- [x] M4-3 Baby stage animation sets + expressions (`LimbRig`).
- [x] M4-4 Synthesized WAV SFX set (`tools/generate_audio.py`, `D-012`).
- [x] M4-5 Music layers by stage (3 sample-locked loops).
- [x] M4-6 Audio compass + parent calls + low-pass (`MC-14`, *Should*).
- [x] M4-7 VFX list (`ART_AND_UI §8`), screen shake with toggle.
- [x] M4-8 Ending: hug scene + polaroid results card.

## M5 — Balance, Polish, Ship (≈ 1.5 blocks)

- [ ] M5-1 Playtest ×5 (human playtesting); compare with targets (`GDD_CORE.md §9`).
- [ ] M5-2 Tune via JSON after human playtests if needed.
- [x] M5-3 Assist mode (*Should*), plus Subtitles toggle, Polaroid reaction, Best time save (*Could*).
- [x] M5-4 Debug-only keys (`F1`–`F5`) gated behind `OS.is_debug_build()`, export filters configured in `export_presets.cfg`.
- [ ] M5-5 Web build uploaded to itch.io (draft) and tested on a second machine/browser.
- [ ] M5-6 Submission page text, screenshots, GIF of a Perfect streak.
- [ ] M5-7 *(Could)* pacifier pickup (deferred per stretch rule).

## M6 — 3D Third-Person Conversion (human-approved, D-017 / D-018)

- [x] M6-1 Log the perspective change (hard stop approved 2026-12-01) and the Kenney CC0 assets; `CREDITS.md`.
- [x] M6-2 `view_3d` JSON section + `Config.view_3d()` / `view_3d_enabled()`.
- [x] M6-3 Pure `ViewMapper` (px → m, lane → Z) and `ModelFit` (AABB recentre/scale) + tests.
- [x] M6-4 `ChaseCamera3D` (45° pitch, 40° yaw to the front side, look-ahead, smoothing, shake).
- [x] M6-5 `Baby3D` primitive rig mirroring `LimbRig` (crawl/stand/walk, wobble roll, fall/bonk/spin/brace/sleepy/hug).
- [x] M6-6 Hazard, milk, checkpoint, event and goal views; rooms (floor, lane bands, walls, doorways, handrail, decor).
- [x] M6-7 Hook into `world.tscn` / `WorldBuilder` (2D hidden, camera snap on reset/respawn/teleport) + F1 debug line.
- [x] M6-8 Beckett screenshot tuning pass (lighting, camera distance, chair/parent scale) + Web export.
- [ ] M6-9 Human playtest of the 3D view: lane readability, hazard tells ≥ 1.2 s, camera comfort; tune `view_3d.camera` in JSON.
- [ ] M6-10 *(optional)* 3D VFX for sparkle/heart/dust/splash bursts (2D `LimbRig` particles are hidden in 3D).

## M7 — Free Movement & Two-Axis Balance (human-approved, D-019)

- [x] M7-1 JSON: new `input` actions, `movement` section, per-stage lateral/pitch keys, `energy.lateral_cost_per_100px`, camera straight behind.
- [x] M7-2 `WobbleModel` pitch + momentum + lateral lean, combined-tilt fall, fall direction; pure `LateralModel`.
- [x] M7-3 `Baby`: tap step with auto-alternating hands, held sideways movement, lean back, row overlap from lateral position.
- [x] M7-4 Touch HUD (left thumb STEP / LEAN BACK, right thumb LEFT / RIGHT), onboarding/title/hint texts, F1 debug balance line, `Baby3D` fore/aft lean + forward/backward falls.
- [x] M7-5 Tests: pitch/momentum sims, lateral model, AT-08 rewrite, camera left/right check (121 pass).
- [ ] M7-6 Human playtest: sideways speed, sudden-stop fall timing, lean-back strength, camera distance; tune JSON.
- [ ] M7-7 *(optional)* HUD balance indicator (2-axis dot) if falls feel unexplained.
- [x] M7-9 Hazards and milk collide by their real sideways width (`lateral_width_px`), not whole rows; static blocks are side walls; 3D props sized from the same values (`D-021`).
- [x] M7-8 Remove the 2D view entirely (`D-020`): world built from JSON only, hazard/pickup scenes reduced to collision, `LimbRig` = animation state, 3D Bean on the title screen, `view_3d.enabled` toggle and `tools/build_scenes.gd` deleted.

## M8 — House Mode (human request, D-025 / D-026)

- [x] M8-1 `data/house.json` floor plan from `../MapLayout.png`: Bean's room, hallway, parents' room, kitchen, living room; doors, walls, dioramas, colliders.
- [x] M8-2 `CrawlSim` (per-limb Q/E/A/D + mouse, support polygon tipping) and `RunSim` (A/D strides, Q/E arm balance, inverted-pendulum lean).
- [x] M8-3 Isometric camera, cutaway shader, balance gizmo, `BabyAvatar` IK posing, Mama turns on the call, golden pacifier / shoes, energy.
- [x] M8-4 Remove the legacy lane mode and its tests/tools (`D-026`).
- [x] M8-7 Floor collision (`D-027`): mesh-based floor colliders for Bean and Mama, floor height map (rugs), auto colliders for raised furniture, baked to `data/floor_bake.res`.
- [x] M8-8 Bean's room as a nursery (`D-028`): procedural crib, mobile, changing table, rocker, toys, play mat, wall paint and decor.
- [ ] M8-5 Human playtest: crawl reach/tip, run lean/arm strength, energy costs, camera size, star thresholds.
- [ ] M8-6 Decide hazards for the house; confirm room/gold model licences (`CREDITS.md`).

---

## Risk Watchlist

| Risk | Trigger | Action |
|---|---|---|
| Wobble not fun | Self-test at M1 feels random | Tune `sway_per_step`, `recovery`, `instability`; keep fall always explainable |
| Web input issues | M3-8 fails | Fix echo/focus handling before any art work |
| Scope creep | New idea not in GDD | Park in `STATE.md`, ignore until M5 |
| Art overrun | M4 > 2 blocks | Freeze at P0 + one background; ship shapes |

## Definition of Shippable

Plays start-to-finish in browser, 60 FPS, no crashes, no soft-locks (checked: pull-up/let-go failures, sleepy loop, pause/resume), audio works after first click, README/itch text ready.
