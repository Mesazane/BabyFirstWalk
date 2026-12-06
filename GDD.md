# Baby First Step — Game Design Document (GDD)

> **Early design (pre-production).** This document describes the original 2D side-view, 3-lane version of the game. The shipped game is the 3D isometric house mode: see [`README.md`](README.md) for the current controls and gameplay, and [`DECISIONS.md`](DECISIONS.md) (D-025 onward) for what changed and why. Tuning data now lives in [`data/house.json`](data/house.json).

> **Project:** `baby-first-step` (`BabyFirstStep`)  
> **Engine:** Godot 4.7.2 (GL Compatibility renderer)  
> **Theme:** *"Back to Basic"*  
> **Source of truth for all numeric balance & level data:** [`baby-first-step/data/balance_and_levels.json`](baby-first-step/data/balance_and_levels.json)

---

## 1. High Concept & Vision

**Baby First Step** is a warm, slapstick, 2D side-scrolling rhythm-balance obstacle game ("QWOP-lite") set across one apartment floor at baby eye level. You play as **Bean**, a determined baby learning to crawl, stand, and walk by alternating two "hand" buttons in rhythm while switching depth lanes, dodging household hazards, and grabbing milk bottles to reach **Mama and Papa's arms** before falling asleep.

- **Pitch:** Crawl, pull up, and take your very first wobbly steps across the house using alternating rhythm controls—dodging toys, puddles, rolling balls, a robot vacuum, and Mochi the cat before your energy runs out.
- **One-line hook:** *The hardest thing you'll ever do is something you already did once: take your first steps.*
- **Session length:** ~60–110 s for an experienced clear; ~2.5–5 min expected for a first clear.

### Design Pillars

1. **Wobbly but fair.** Balance is clumsy by design, yet every fall is explainable (wrong hand, mashing too fast, stalling too long, or hitting a hazard). No random deaths.
2. **Back to basic, literally.** Movement uses only two alternating buttons. Difficulty grows organically across three locomotion stages (`crawl` → `stand` → `walk`), not button bloat.
3. **Cute chaos, readable at a glance.** Oversized household furniture, high-contrast saturated gameplay objects over pastel desaturated rooms, and clear visual/audio tells before hazards strike.
4. **Short and replayable.** Running out of energy causes a soft nap ("Sleepy") with an instant checkpoint retry rather than a harsh game-over screen; mastery earns 1–3 stars and a Polaroid keepsake.

**Anti-pillars (explicitly out of scope):** No combat, no stairs or multiple floors, no inventory/upgrades, no text-heavy tutorials, no multiplayer, and no procedural level generation.

---

## 2. Controls & Accessibility (`MC-01`, `D-014`)

Two simultaneous keyboard schemes, full gamepad support, and automatic mobile touch controls are active together:

| Action | Keyboard A | Keyboard B | Gamepad | Touch HUD (Mobile / `Auto`/`On`) |
|---|---|---|---|---|
| **Left Hand** (`hand_left`) | `A` | `←` | `L1` / `LT` (analog ≥ 0.5) | `L HAND` pad (bottom-right) |
| **Right Hand** (`hand_right`) | `D` | `→` | `R1` / `RT` (analog ≥ 0.5) | `R HAND` pad (bottom-right) |
| **Lane Back** (`lane_back`, toward wall / lane 0) | `W` | `↑` | `D-pad Up` / Left Stick Up | `▲ BACK` button (bottom-left) |
| **Lane Front** (`lane_front`, toward camera / lane 2) | `S` | `↓` | `D-pad Down` / Left Stick Down | `▼ FRONT` button (bottom-left) |
| **Brace** (`brace`, hold to sit & steady) | `Space` | `Space` | `A` | `BRACE` hold pad (bottom-left) |
| **Pause** (`pause`) | `Esc` | `Esc` | `Start` | Top-right `\|\|` HUD button |

- **Echo protection:** Key repeats (`InputEvent.is_echo()`) are ignored—holding a hand key registers only one press.
- **Focus auto-pause:** Switching tabs or losing window focus automatically pauses active runs and clears held inputs.
- **Assist Mode (`assist_mode`):** Widens timing windows (`×1.5`), disables mash wobble kicks (`same_hand` / `too_fast`), and halves idle energy drain (`×0.5`).
- **Comfort toggles:** Screen shake, wobble edge vignette, parent voice subtitles, master volume, and Touch Controls (`Auto / On / Off`) are configurable in Title/Pause menus.

---

## 3. Core Loop & Locomotion Mechanics (`MC-02`–`MC-07`)

### Moment-to-Moment Rhythm Loop

1. **Alternate hands** (`left = -1`, `right = +1`) within the current stage's timing window:
   - `perfect` / `good`: Moves full or `0.9×` step distance, reduces current wobble via `recovery`, and builds `combo` (up to `1.3×` step distance at combo 10).
   - `early` / `late`: Moves `0.7×` / `0.6×`, minimal wobble recovery, resets combo.
   - `same_hand`: Weak shuffle (`0.3×`), resets combo, adds `same_hand_kick` wobble.
   - `too_fast` (`dt < min_interval`): Rejected (0 distance, `last_step_time` unchanged so spamming cannot reset rhythm), adds `too_fast_kick` wobble.
2. **Wobble Inverted Pendulum (`MC-04`):**
   - Each valid step adds directional sway (`sway_per_step`) while applying grade-based recovery.
   - Off-center wobble grows away from center proportionally to `instability` and slows via `damping` + minor `ambient_jitter`.
   - Reaching `|wobble| >= fall_threshold` (`1.0`) triggers **Fallen** (`FALLEN` state): `-5` energy, combo reset, wobble reset, stun for `stun_after_fall` seconds.
   - At `|wobble| > 0.7`, Bean sweats, tilts up to `±18°`, and triggers the red screen-edge vignette.
3. **Brace (`MC-06`):**
   - Holding `Brace` sits Bean down (`sit_down_time = 0.15 s`) into `BRACED`: wobble decays exponentially (`stabilize_rate = 3.0`), `can_fall_while_braced = false`, and idle energy drain reduces to `0.4×`. Hazards can still hit a braced baby.
4. **Energy & Sleepy (`MC-07`):**
   - Max/Start energy is `100`. Energy drains passively (`0.25/s`), per step (`0.8` / `1.1` / `1.4`), per lane change (`0.5`), on falls (`5`), and on hazard collisions.
   - Collecting a **Milk Bottle** restores `+25` energy (capped at `100`).
   - Entering a new room lifts energy to at least `room_entry_floor` (`50`).
   - Reaching `0` triggers **Sleepy**: Bean yawns for `1.5 s`, fades to cream (`"Zzz..."`), increments `retries`, and respawns at the last checkpoint with `60` energy.

---

## 4. Stage Progression & Transition Events (`MC-11`)

| Stage | Room | Feel & Balance Profile | Step Length | Energy / Step | Perfect Window | Good Window | Special Rule |
|---|---|---|---|---|---|---|---|
| **Crawl** | Bedroom | Cozy, very stable (`instability 0.15`) | 56 px | 0.8 | 0.35–0.60 s | 0.25–0.80 s | Gentle onboarding; first 400 px empty |
| **Stand** | Hallway | Wobbly (`instability 0.70`) | 48 px | 1.1 | 0.40–0.60 s | 0.30–0.75 s | **Wall assist** in back lane (`0`) halves instability (`×0.5`) |
| **Walk** | Kitchen & Living | Fast & fragile (`instability 1.30`) | 80 px | 1.4 | 0.38–0.55 s | 0.28–0.70 s | Slow (`0.8 s`) or sloppy cadence causes frequent falls |

- **Pull-up Event (Hallway `x = 60`):** `6` alternating presses near `0.5 s ± 0.25 s` (`-6` energy, `-2` regress on error) upgrades Bean from `crawl` → `stand`.
- **Let-go Event (Kitchen & Living `x = 60`):** `8` alternating presses near `0.45 s ± 0.20 s` (`-8` energy, `-3` regress on error) upgrades Bean from `stand` → `walk`.

---

## 5. World, 3-Lane Layout, Hazards & Pickups (`MC-08`–`MC-12`)

The world spans **10,200 px** horizontally across **3 depth lanes** (`0 = Back/Wall`, `1 = Middle`, `2 = Front/Camera`, `y` offsets `-70 / 0 / +70 px` around floor baseline `560 px`). Switching lanes takes `0.35 s`, costs `0.5` energy, adds `0.15` wobble kick, and collides with both source and destination lanes during the transition.

### Room Breakdown

1. **Bedroom (`3,000 px`, Crawl):** Teaches rhythm (`A`/`D` prompts for 4 steps), lane hint (`W`/`S` before `x = 700`), `toy_blocks`, `pillow_pile`, `rolling_ball`, and 2 `milk_bottle` pickups.
2. **Hallway (`2,400 px`, Stand):** Entry `pull_up` event, back-lane handrail (`wall_assist`), `shoe_pile`, `robot_vacuum` patrol, `spill_puddle`, **Mochi** the `cat`, and 2 `milk_bottle` pickups.
3. **Kitchen & Living Room (`4,800 px`, Walk):** Entry `let_go` event, mid-room checkpoint at local `x = 2,500`, `chair_legs`, full-width `rug_edge`, fast `robot_vacuum`, `rolling_ball`, `cat`, `spill_puddle`, 4 `milk_bottle` pickups, and the **Goal (`parents_arms`)** at local `x = 4,700` (`world_x = 10,100`, `trigger_radius = 80 px`).

### Hazard & Pickup Roster

| Type | Behavior | Visual / Audio Tell | Counter | Effect on Hit |
|---|---|---|---|---|
| **Toy Blocks** (`toy_blocks`) | `static_block` (120 px) | Bright primary blocks + roof; wiggle on approach | Change lane | Stops at left edge, `-6` energy, 40 px knockback, `0.6 s` bonk |
| **Shoe Pile** (`shoe_pile`) | `static_block` (140 px) | Brown sneakers + waving stink lines | Change lane | `-3` energy, 25 px knockback, `0.4 s` bonk |
| **Chair Legs** (`chair_legs`) | `static_block` (160 px, multi-lane) | Tall oversized brown chair legs | Change lane | `-6` energy, 40 px knockback, `0.6 s` bonk |
| **Pillow Pile** (`pillow_pile`) | `slow_zone` (300 px) | Lavender cushions; bounce on enter | Avoid lane or push through | `0.6×` step length inside zone |
| **Spill Puddle** (`spill_puddle`) | `slide_zone` (300 px) | Glossy blue ellipse + splash VFX/SFX | Avoid lane or Brace before entry | `2.0×` wobble kicks inside; slides `+40 px` on exit (cancelled if falling) |
| **Rug Edge** (`rug_edge`) | `trip_zone` (220 px, all lanes) | Raised coral/cream fringed border | Land `perfect` steps | Non-perfect step adds `+0.35` directional wobble kick |
| **Rolling Ball** (`rolling_ball`) | `approaching_projectile` | Rumble SFX + growing shadow + motion lines | Change lane | Rolls left at `140 px/s`; `-7` energy, 60 px knockback, `0.6 s` bonk |
| **Robot Vacuum** (`robot_vacuum`) | `patrol` (Roomby) | Charcoal disc, blinking lime LED, motor hum, floor line | Time pass or switch lane | `-10` energy, `1.2 s` spin-out (`SPUN`), `1.0 s` contact cooldown |
| **Cat** (`cat`) | `lane_crossing` (Mochi) | Meow SFX + tail twitch + `"!"` bubble (`0.5 s` before cross) | Brace/wait or switch far lane | Crosses diagonally over `3.0 s`; `-4` energy, `0.8 s` spin-out (`SPUN`) |
| **Milk Bottle** (`milk_bottle`) | Pickup (`50 px` radius) | White bottle, blue cap, 40% glow, bob & sparkle | Enter lane | `+25` energy; reappears on Sleepy respawn from earlier checkpoint |

---

## 6. Audio, UI, Narrative & Scoring (`MC-13`, `MC-14`)

- **Wordless Environmental Narrative:** Morning light in the Bedroom (cot, mobile, Mr. Bunny), family photos + an empty `"First Steps"` frame in the Hallway, breakfast kitchen + balloons + camera tripod near the living room rug, culminating in a Polaroid camera flash and hug.
- **Audio Compass (`MC-14`):** Every `6–9 s`, Mama or Papa calls out (`parent_call_1..6.wav`). Proximity (`audible_start_distance = 4,200 px`) smoothly ramps `Voice` bus volume (`-30 dB` → `-3 dB`) and opens the low-pass filter (`900 Hz` → `12,000 Hz`), mirrored visually by the pulsing bottom-center heart and optional subtitles. Doorways grant a `3 s` `+6 dB` clarity boost. No gameplay effect.
- **HUD:** Top-left animated milk bottle (`#FF6B6B` + shake < 25%), top-right combo heart (visible at `combo ≥ 3`), bottom-center parent compass heart + subtitles, screen-edge wobble vignette (`|wobble| > 0.7`), floating prompts, room toasts, `"Zzz..."` cream Sleepy fade, and Polaroid Results card.
- **Star Rating:**
  - `★` Reach Mama & Papa's arms.
  - `★★` Reach parents with `0` Sleepy retries.
  - `★★★` `0` retries AND `(falls + bonks) <= 8` AND `time <= 240 s`.
