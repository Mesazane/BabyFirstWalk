# Tech Stack & Architecture — Baby First Step

> Decisions are logged in `DECISIONS.md` (D-001, D-002, D-003, D-004). If this file and `DECISIONS.md` disagree, `DECISIONS.md` wins.

## 1. Stack

| Concern | Choice | Why |
|---|---|---|
| Engine | **Godot 4.x** (record exact version in `STATE.md`; target 4.3+) | Light, fast iteration, solid 2D, good web export, already used by the team |
| Language | **GDScript** with static typing | Fastest to write, agent-friendly, no build step |
| Renderer | **Compatibility** | Required for Web export; plenty for flat 2D |
| Dimension | 2D side view, 3 depth lanes (y-offset + z-index) | Lowest-risk way to get "obstacle avoidance" with only two step buttons |
| Physics | **No rigid-body physics for the baby.** Custom step/wobble model (D-003). `Area2D` only for overlaps. | Deterministic, tunable, no ragdoll jank |
| Data | One JSON: `data/balance_and_levels.json` | Tune without touching code; agent-safe |
| Target | Web (itch.io HTML5) primary, Windows/Linux/macOS desktop secondary | Jam submission convenience |
| VCS | Git; small commits per mechanic (`MC-xx`) | Traceability |
| Dev agents | Any agent that reads `AGENTS.md` (Antigravity, Claude Code, Codex, etc.) | Tool-agnostic docs |

## 2. Project Layout (Godot project at repo root)

```
game-project/
├── AGENTS.md  PLAN.md  STATE.md  DECISIONS.md      # agent control files
├── docs/                                           # design docs (excluded from exports)
├── data/balance_and_levels.json                    # res://data/...
├── .agents/skills/implement-mechanic/SKILL.md
├── project.godot                                   # created in M0
├── scenes/
│   ├── main.tscn                 # root: switches Title / World / Results
│   ├── title.tscn   results.tscn   pause_menu.tscn
│   ├── world/world.tscn          # built at runtime from JSON by WorldBuilder
│   ├── baby/baby.tscn            # sim Node2D + LimbRig state + hitbox (no art)
│   ├── view3d/{view_3d,baby_3d}.tscn   # the only renderer (D-017, D-020)
│   ├── hazards/{static_block,zone,rolling_ball,robot_vacuum,cat}.tscn
│   ├── pickups/milk_bottle.tscn
│   └── ui/{hud,prompt,debug_overlay}.tscn
├── scripts/
│   ├── core/{config.gd, event_bus.gd, game_state.gd}
│   ├── baby/{baby.gd, step_judge.gd, wobble_model.gd, energy_model.gd, limb_rig.gd}
│   ├── world/{world_builder.gd, checkpoint.gd, goal.gd, transition_event.gd}
│   ├── view3d/*.gd                # 3D view layer (reads the sim, never writes it)
│   ├── hazards/{hazard_base.gd, static_block.gd, zone.gd, rolling_ball.gd, patrol_vacuum.gd, cat_crossing.gd}
│   ├── pickups/milk_bottle.gd
│   ├── audio/audio_director.gd
│   └── ui/{hud.gd, results.gd, debug_overlay.gd}
├── assets/{art,audio,fonts}/
├── tests/                         # headless tests (SceneTree scripts)
└── tools/balance_check.py         # read-only budget + wobble sanity script
```

Agents may create `scenes/`, `scripts/`, `assets/`, `tests/` and their contents freely. Adding new top-level folders or docs requires a `DECISIONS.md` entry.

## 3. Autoloads (Project Settings → Globals)

| Name | Script | Responsibility |
|---|---|---|
| `Config` | `scripts/core/config.gd` | Loads and validates JSON once; typed accessors (`Config.stage("walk")`, `Config.hazard("cat")`, `Config.rooms()`); `reload()` for debug |
| `EventBus` | `scripts/core/event_bus.gd` | Signals only (see MECHANIC_CORE_LOOP §2) |
| `GameState` | `scripts/core/game_state.gd` | Energy, run stats (time, falls, bonks, milk, retries), last checkpoint, assist flag, pause |
| `AudioDirector` | `scripts/audio/audio_director.gd` | Music layers, parent-call scheduler, bus volume/low-pass (MC-14) |

`Config` must **fail loudly** (push_error + quit in debug) when a required key is missing, and expose `schema_version`.

## 4. Key Classes

| Class | Kind | Notes |
|---|---|---|
| `StepJudge` | `RefCounted`, static | Pure `grade()` (MC-02) |
| `WobbleModel` | `RefCounted` | `tick(dt)`, `apply_step(side, grade)`, `kick(v)`, `reset()`; no node access |
| `EnergyModel` | `RefCounted` | Pure math + clamp; GameState owns the instance |
| `Baby` | `CharacterBody2D`-free `Node2D` | State machine (MC-01…08), owns models, drives `LimbRig` |
| `LimbRig` | `Node` | Animation state only (pose, expression, limb swing tweens on each step); `Baby3D` draws it (D-020) |
| `WorldBuilder` | `Node` | Reads `rooms[]`, instantiates hazards/pickups/events at world x |
| `HazardBase` | `Area2D` | `lanes: Array[int]`, `occupies(lane)`, `on_baby_overlap(baby)` |
| `TransitionEvent` | `Node` | Rhythm-sequence event (MC-11) |
| `ChaseCamera3D` | `Camera3D` | Straight behind the baby, look-ahead, smoothing, shake (D-019) |

**Typing & style:** `class_name` on shared classes, typed vars/returns, `snake_case` files/functions, `PascalCase` classes, `SCREAMING_SNAKE` constants only for non-balance constants. Signals named in past tense (`step_taken`, `fell`).

## 5. Rendering & Lanes

- Viewport 1280×720, stretch mode `canvas_items`, aspect `keep`.
- Floor baseline y = 560; lane y-offsets from `lane.y_offsets_px` (−70, 0, +70).
- Z-sort by lane: lane 0 z=0, lane 1 z=10, lane 2 z=20; baby and hazards in the same lane share z, baby slightly above.
- Each lane has a soft shadow under moving entities (`Sprite2D` ellipse).
- Parallax: `ParallaxBackground` layers at 0.3 / 0.6; foreground decoration at 1.2 only at screen edges.

## 6. Collision Approach

- One physics layer for gameplay overlaps: layer 1 `baby`, layer 2 `hazard`, layer 3 `pickup`, layer 4 `zone`, layer 5 `trigger`.
- `Area2D` overlaps in x only (tall rectangles). **Lane filtering is done in script** using the lane arrays from JSON, so lanes stay data-driven.
- Moving hazards update an exposed `current_lane` (cat) or fixed lane (vacuum, ball).

## 7. Data Loading & Validation

```gdscript
# config.gd (sketch)
const PATH := "res://data/balance_and_levels.json"
var _d: Dictionary
func _ready() -> void:
    var txt := FileAccess.get_file_as_string(PATH)
    var parsed = JSON.parse_string(txt)
    assert(parsed is Dictionary, "balance json invalid")
    _d = parsed
    _validate()
func stage(name: String) -> Dictionary: return _d.stages[name]
```

Validation checklist (M0): required top-level keys exist; every `rooms[].spawns[].type` exists in `hazards` or `pickups`; every lane in 0..`lane.count−1`; stage names valid; `perfect` ⊂ `good` windows; no hazard in first 400 px of a room.

> ⚠️ **Export gotcha:** non-resource files are not exported by default. In every export preset add `*.json` to *Resources → Filters to export non-resource files/folders*, and add `docs/*, .agents/*, tools/*, *.md` to *Filters to exclude*.

## 8. Audio

- Buses: `Master` → `Music`, `SFX`, `Voice`. Low-pass effect on `Voice` for the parent compass (`AudioEffectLowPassFilter`, `cutoff_hz`).
- Music layers via `AudioStreamPlayer` ×3 synced; fade layers by stage.
- All SFX through `AudioDirector.play(&"name")` so sounds can be swapped without touching gameplay.
- Placeholder SFX allowed (generated beeps) until M4; do not block mechanics on audio.

## 9. Performance Budget

- 60 FPS on a mid laptop in browser; ≤ 150 draw calls; ≤ 60 active nodes with `_process`.
- Hazards sleep (`process_mode = DISABLED`) until within 1.5× viewport width of the baby.
- Textures: ≤ 2048², lossless import for vector art, atlases optional.

## 10. Web Export Notes

- Preset "Web", Compatibility renderer. Godot 4.3+ exports single-threaded by default, which avoids cross-origin-isolation headers on itch.io — **verify in the export dialog**.
- Test the exported build in a real browser at **M3** (not M5): key repeat, focus loss, audio unlock on first click.
- Add a "Click to start" screen so the browser allows audio.
- Command: `godot --headless --path . --export-release "Web" build/web/index.html`.

## 11. Testing

- **Pure-logic tests** (`tests/`): `StepJudge`, `WobbleModel`, `EnergyModel`, `Config` validation, scripted rhythm sims reproducing the reference table in `MECHANIC_CORE_LOOP.md` MC-04.
- Run: `godot --headless --path . -s res://tests/run_tests.gd` (a `SceneTree` script that prints `PASS/FAIL` per test and quits with non-zero on failure).
- **Smoke test** after any change: `godot --headless --path . --quit-after 120` must print no errors.
- **Manual checklist** per mechanic lives in the acceptance tests (`MECHANIC_CORE_LOOP.md` §4).
- Verify exact CLI flags with `godot --help` for the installed version.

## 12. Licensing & Credits

- Prefer CC0/own assets. Keep a `CREDITS.md` only if third-party assets are added (that needs a `DECISIONS.md` entry).
- Fonts: SIL OFL (e.g. Fredoka / Baloo 2) are fine.
