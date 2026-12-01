# Baby First Step

A warm, wobbly 2D rhythm-balance game built with **Godot 4.7.2** for the *"Back to Basic"* theme.  
Alternate two hand buttons in rhythm to crawl, pull up, stand, and walk across three depth lanes from the Bedroom to Mama and Papa's arms before your milk energy runs out.

---

## Controls

| Action | Keyboard A | Keyboard B | Gamepad | Touch HUD (Mobile / `Auto`) |
|---|---|---|---|---|
| **Left Hand** | `A` | `←` | `L1` / `LT` | `L HAND` |
| **Right Hand** | `D` | `→` | `R1` / `RT` | `R HAND` |
| **Lane Back (Wall)** | `W` | `↑` | `D-pad Up` / Left Stick Up | `▲ BACK` |
| **Lane Front (Camera)** | `S` | `↓` | `D-pad Down` / Left Stick Down | `▼ FRONT` |
| **Brace & Steady** | `Space` *(hold)* | `Space` *(hold)* | `A` *(hold)* | `BRACE` *(hold)* |
| **Pause** | `Esc` | `Esc` | `Start` | Top-right `\|\|` |

> **Dev Debug Hotkeys (debug/editor runs only):** `F1` toggle debug HUD · `F2` +25 energy · `F3` teleport to next room · `F4` toggle Assist Mode · `F5` reload `data/balance_and_levels.json`.

---

## Project Layout

- `baby-first-step/` — Godot 4.7 project root (`project.godot`, `export_presets.cfg`, `scenes/`, `scripts/`, `data/balance_and_levels.json`, `assets/audio/`, `tests/`, `tools/`).
- `../GDD.md` — Consolidated Game Design Document.
- `../TDD.md` — Consolidated Technical Design Document.
- `../README.md` — External run & build guide.

---

## 1. Running Locally (Desktop & Godot Editor)

### Prerequisites
- **Godot 4.7+** (verified on `Godot 4.7.2.stable` with Compatibility renderer)
- **Python 3** (optional, for balance checks and regenerating WAV audio)

### Open & Play in Godot Editor
```bash
godot --path /home/ramirez/GodotGames/baby-first-step --editor
```
Double-click `scenes/world/world.tscn` (full 3-room level + Baby + hazards), `scenes/main.tscn` (Title & UI layers), or `scenes/baby/baby.tscn` in the FileSystem dock to view and edit scenes directly in the **2D** workspace. Press **F5** (Run Project) inside Godot Editor, or launch directly from CLI:
```bash
godot --path /home/ramirez/GodotGames/baby-first-step
```

### Run Automated Tests & Checks
```bash
cd /home/ramirez/GodotGames/baby-first-step

# 1. Validate JSON balance, energy budget, and Python wobble sims
python3 tools/balance_check.py

# 2. Run all 69 Godot headless unit + scene acceptance tests
godot --headless --path . -s res://tests/run_tests.gd

# 3. Headless smoke test (120 frames)
godot --headless --path . --quit-after 120

# (Optional) Regenerate all 29 PCM WAV audio files or rebuild .tscn scenes from JSON
python3 tools/generate_audio.py
godot --headless --path . -s res://tools/build_scenes.gd
```

---

## 2. Building & Deploying for Web (HTML5 / itch.io)

The project already includes a pre-configured `"Web"` preset in `export_presets.cfg` with:
- Compatibility renderer (`gl_compatibility`)
- Single-threaded export (`variant/thread_support=false`) so itch.io works **without** SharedArrayBuffer / cross-origin isolation headers
- `*.json` explicitly included in `include_filter` so `data/balance_and_levels.json` loads in exported builds

### Step 1: Install Godot 4.7.2 Export Templates
In Godot Editor:
1. Open **Editor → Manage Export Templates…**
2. Click **Download and Install** for your installed Godot version (`4.7.2.stable`).
*(Alternatively on Linux, install from the official Godot release `.tpz` into `~/.local/share/godot/export_templates/4.7.2.stable/`.)*

### Step 2: Export the Web Build
**Via CLI:**
```bash
cd /home/ramirez/GodotGames/baby-first-step
mkdir -p build/web
godot --headless --path . --export-release "Web" build/web/index.html
```
**Or via Godot Editor:** **Project → Export… → Web → Export Project…** → save to `build/web/index.html`.

### Step 3: Test Locally Over HTTP
> Browsers block WebAssembly/fetch over `file://` URLs. Always serve `build/web/` via a local HTTP server:
```bash
cd /home/ramirez/GodotGames/baby-first-step/build/web
python3 -m http.server 8060
```
Open `http://localhost:8060` in Chrome/Firefox and click **"Click to Start & Play!"** (required by browser autoplay policy to unlock WebAudio).

### Step 4: Upload to itch.io
1. Zip the contents of `build/web/` so `index.html` is at the **root** of the archive:
   ```bash
   cd /home/ramirez/GodotGames/baby-first-step/build/web
   zip -r ../baby-first-step-web.zip .
   ```
2. On itch.io, set **Kind of project = HTML**, upload `baby-first-step-web.zip`, check **"This file will be played in the browser"**, set viewport dimensions to `1280 × 720` (fullscreen button enabled). Because `variant/thread_support=false` is enabled, **SharedArrayBuffer support does not need to be toggled on**.

---

## 3. Building for Mobile (Android & iOS)

The game supports automatic landscape touch controls (`D-014`) via `scripts/ui/touch_controls.gd`. When running on Android or iOS, `TouchControls: Auto` automatically displays ergonomic `▲ BACK`, `▼ FRONT`, `BRACE`, `L HAND`, and `R HAND` buttons.

### A. Android (`.apk` / Google Play `.aab`)

#### Prerequisites
1. **Godot 4.7.2 Export Templates** installed (see Web Step 1).
2. **Android SDK** (Command-line Tools, Platform-Tools `adb`, Build-Tools, NDK) + **OpenJDK 17** (`JAVA_HOME` configured).
3. Configure paths once in **Godot Editor → Editor Settings → Export → Android**:
   - **Android SDK Path** (e.g., `~/Android/Sdk`)
   - **Java SDK Path** (JDK 17)
   - **Debug Keystore** (generate with `keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999`)

#### Export Debug/Test APK
```bash
cd /home/ramirez/GodotGames/baby-first-step
mkdir -p build/android
godot --headless --path . --export-debug "Android" build/android/BabyFirstStep-debug.apk
```
*(Or use **Project → Export… → Android → Export Project…** in the Editor.)*

Install onto a USB-debugging Android device:
```bash
adb install -r build/android/BabyFirstStep-debug.apk
```

#### Export Release AAB (Google Play)
1. In **Project → Export… → Android**:
   - Set **Gradle Build → Use Gradle Build** = `On` and **Export Format** = `Export AAB` (requires running **Project → Install Android Build Template…** once).
   - Provide your release `.keystore`, alias, and password under **Keystore → Release**.
2. Export via Editor or:
   ```bash
   godot --headless --path . --export-release "Android" build/android/BabyFirstStep.aab
   ```

### B. iOS (macOS + Xcode)

#### Prerequisites
- A **Mac running macOS** with **Xcode** installed and an Apple Developer account (free personal team works for local device testing; paid program required for App Store / TestFlight).
- Godot 4.7.2 Export Templates installed on macOS.

#### Export Xcode Project & Build
1. Open the project in Godot on macOS.
2. Go to **Project → Export… → iOS**:
   - Verify **Bundle Identifier** (`com.babyfirststep.game` or your own unique reverse-DNS ID).
   - Enter your **App Store Team ID** under **Application → App Store Team ID**.
3. Click **Export Project…** to generate `build/ios/BabyFirstStep.xcodeproj` (or `.ipa` via Xcode archive):
   ```bash
   mkdir -p build/ios
   godot --headless --path . --export-release "iOS" build/ios/BabyFirstStep.ipa
   ```
4. Open the generated `.xcodeproj` in **Xcode**, select your connected iPhone/iPad (landscape orientation is pre-configured), verify **Signing & Capabilities**, and press **Run (`Cmd + R`)** or **Product → Archive** for TestFlight/App Store distribution.

---

## Troubleshooting

- **JSON not found in exported build:** Verify `include_filter="*.json"` is present in `export_presets.cfg` (or *Resources → Filters to export non-resource files/folders* in the Export dialog).
- **No sound in Web browser:** Always serve `build/web/` over `http://` (not `file://`) and start via the **"Click to Start & Play!"** button so the browser unlocks the AudioContext.
- **Headless sandbox write error on Linux:** If running Godot in a restricted sandbox where `~/.local/share/godot` is read-only, set `XDG_DATA_HOME=/tmp/godot_data XDG_CONFIG_HOME=/tmp/godot_cfg XDG_CACHE_HOME=/tmp/godot_cache` before invoking `godot --headless`.
- **Testing touch HUD on desktop:** On the Title Screen or Pause Menu, click **Touch Controls: Auto** until it reads **Touch Controls: On**.
