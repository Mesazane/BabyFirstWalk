# Baby First Step

A warm, wobbly 3D physics-balance game built with **Godot 4.7.2** for the *"Back to Basic"* theme.
Bean wants Mama. Crawl out of your room limb by limb, pull up at the end of the hallway, and run, arms flailing, into the living room and into her arms. Two golden treasures hide in the parents' room and the kitchen.

---

## Controls

| Phase | Input | Effect |
|---|---|---|
| **Crawl** (Bean's room → last third of the hallway) | hold `Q` / `E` / `A` / `D` | lift left hand / right hand / left knee / right knee; release to put it down |
| | mouse | where the lifted limb reaches |
| **Run** (last third of the hallway → Mama) | tap `A` / `D` in turn | stride (same leg twice or mashing kicks your balance) |
| | hold `Q` / `E` | throw out the left / right arm and lean that way; both = steady but slower |
| | mouse | where Bean runs |
| Any | `Esc` | pause / resume |

Gamepad: L1/R1 = hands/arms, L2/R2 = knees/legs, left stick aims. On the floor, the support polygon and centre of mass (crawl) or the lean ring (run) turn red before a fall.

Golden Pacifier (parents' room): energy drains 45 % slower. Golden Baby Shoes (kitchen): +30 % speed.

---

## Project Layout

- `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`
- `data/house.json`: every tuning number and the floor plan (rooms, doors, props, Mama, items, scoring)
- `scripts/core/`: `EventBus`, `GameState` autoloads; `scripts/audio/audio_director.gd`
- `scripts/house/`: the game (crawl/run sims, collision, house builder, iso camera, cutaway, avatar, HUD, level); `nursery_kit.gd` builds the nursery props from data (`"kit"` props)
- `scripts/ui/`: title, pause menu, results; `assets/ui/cozy_theme.tres`: button theme
- `scenes/`: `main.tscn`, `house/house.tscn`, `title.tscn`, `pause_menu.tscn`, `results.tscn`
- `shaders/world_cutout.gdshader`: hides walls between the camera and Bean
- `data/floor_bake.res`: baked floor data (rug heights, furniture colliders, floor colliders of Bean and Mama); rebuild with `tools/bake_floor.gd`
- `tests/`: `house_tests.gd` (headless), `house_capture.gd` (windowed screenshots)
- `tools/`: `bake_floor.gd`, `generate_audio.py`, model inspection helpers
- `../MapLayout.png`: the floor plan; `../GDD.md`, `../TDD.md`: design docs

---

## 1. Running Locally

Prerequisites: **Godot 4.7+** (verified on `4.7.2.stable`, Compatibility renderer). Python 3 only to regenerate audio.

```bash
godot --path /home/ramirez/GodotGames/FP-TPG/BabyFirstWalk --editor
```

Press **F5** to play from the title, or open `scenes/house/house.tscn` and press **F6** to start in the house directly.

### Tests

```bash
cd /home/ramirez/GodotGames/FP-TPG/BabyFirstWalk
```

Headless tests (collision, crawl/run physics, layout data, scoring, floor contact, title → Mama → results flow):

```bash
godot --headless --path . -s res://tests/house_tests.gd
```

Re-bake the floor data after changing rooms, props, doors, walls, the `floor` settings in `data/house.json`, or the baby / Mama models (the tests fail when the bake is stale):

```bash
godot --headless --path . -s res://tools/bake_floor.gd
```

Headless smoke run:

```bash
godot --headless --path . --quit-after 240
```

Windowed screenshots (add `poses` after the folder for a close-up pose sheet, or `room` for Bean's room):

```bash
godot --path . --resolution 1280x720 -s res://tests/house_capture.gd -- /tmp/bean_shots
```

---

## 2. Building & Deploying for Web (HTML5 / itch.io)

The `"Web"` preset in `export_presets.cfg` uses:
- the Compatibility renderer (`gl_compatibility`), WebGL2
- a single-threaded export (`variant/thread_support=false`), so itch.io works **without** SharedArrayBuffer / cross-origin isolation headers
- `include_filter="*.json"`, so `data/house.json` ships in the build

### Step 1: Install the Godot 4.7.2 export templates
**Editor → Manage Export Templates… → Download and Install** (or unpack the official `.tpz` into `~/.local/share/godot/export_templates/4.7.2.stable/`).

### Step 2: Export
```bash
cd /home/ramirez/GodotGames/FP-TPG/BabyFirstWalk && mkdir -p build/web && godot --headless --path . --export-release "Web" build/web/index.html
```
Or **Project → Export… → Web → Export Project…** → `build/web/index.html`.

### Step 3: Test over HTTP
Browsers block WebAssembly over `file://`; serve the folder:
```bash
cd /home/ramirez/GodotGames/FP-TPG/BabyFirstWalk/build/web && python3 -m http.server 8060
```
Open `http://localhost:8060` and click **"Click to Start & Play!"** (unlocks WebAudio).

### Step 4: Upload to itch.io
```bash
cd /home/ramirez/GodotGames/FP-TPG/BabyFirstWalk/build/web && zip -r ../baby-first-step-web.zip .
```
On itch.io: **Kind of project = HTML**, upload the zip, tick **"This file will be played in the browser"**, viewport `1280 × 720` with the fullscreen button. SharedArrayBuffer support is not needed.

> Android and iOS presets are still in `export_presets.cfg`, but the game has no touch controls; it is built for desktop browsers.

---

## Troubleshooting

- **JSON not found in an exported build:** check `include_filter="*.json"` in `export_presets.cfg`.
- **No sound in the browser:** serve over `http://` and start with the **"Click to Start & Play!"** button.
- **Boxes instead of symbols in the web build:** the web build has no system font fallback; keep UI text ASCII (or bundle a font).
- **Headless sandbox write error on Linux:** set `XDG_DATA_HOME=/tmp/godot_data XDG_CONFIG_HOME=/tmp/godot_cfg XDG_CACHE_HOME=/tmp/godot_cache` before `godot --headless`.
