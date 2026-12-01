# MECHANIC — Core Loop (Rules Specification)

> **Audience:** implementing AI agents and humans.
> **Rule 0:** every number lives in `data/balance_and_levels.json`. This document names the **JSON key** (e.g. `stages.walk.sway_per_step`). Never copy a value into code.
> **Rule 1:** each section `MC-xx` is one implementable unit. Implement in the order listed in `PLAN.md`.
> **Rule 2:** logic that can be pure (judge, wobble, energy math) goes in `RefCounted` classes with no node dependencies, so it can be unit-tested headless.

---

## 0. Conventions

- Time in seconds, distance in pixels, base viewport 1280×720.
- Hands: `left = −1`, `right = +1`.
- Lanes: `0` back/wall, `1` middle, `2` front/camera.
- Stages: `crawl`, `stand`, `walk` → config at `stages.<name>`.
- Grades (`StringName`): `&"perfect"`, `&"good"`, `&"early"`, `&"late"`, `&"same_hand"`, `&"too_fast"`.
- World x = `room.start_x + spawn.x` (JSON spawns are **room-local**; `room.start_x` = sum of previous room lengths).
- Spawn `x` is the **left edge** of the object's footprint; width/length extend to the right.

---

## 1. Entities & Player State Machine

### Baby states

| State | Meaning | Accepts hand input | Accepts lane input | Idle drain |
|---|---|---|---|---|
| `IDLE` | Standing/sitting still | yes | yes | 1× |
| `STEPPING` | Mid step tween (`step.step_move_duration`) | yes (queued as next press) | yes | 1× |
| `BRACED` | Sitting (Space held) | no | no | `energy.brace_drain_mult` |
| `FALLEN` | Fall stun (`stages.<s>.stun_after_fall`) | no | no | 1× |
| `BONKED` | After static hazard / ball (`hazards.<h>.bonk_cooldown`) | no | yes | 1× |
| `SPUN` | Vacuum spin-out / cat plop (`stun`) | no | no | 1× |
| `EVENT` | Pull-up / Let-go rhythm event | event-specific | no | 1× |
| `SLEEPY` | Energy 0 | no | no | — |
| `HUGGED` | Goal reached | no | no | — |

### Transitions (summary)

```
IDLE/STEPPING ──|wobble|≥threshold──► FALLEN ──timer──► IDLE (combo=0, wobble=0)
IDLE/STEPPING ──static hit / ball──► BONKED ──cooldown──► IDLE
IDLE/STEPPING ──vacuum / cat───────► SPUN   ──timer────► IDLE
IDLE ──hold brace──► BRACED ──release──► IDLE
any (except SLEEPY/HUGGED) ──energy ≤ sleepy_at──► SLEEPY ──fade + respawn──► IDLE
IDLE/STEPPING ──reach event x──► EVENT ──success──► IDLE (stage upgraded)
IDLE/STEPPING ──reach goal──► HUGGED
```

Post-hit invulnerability (`hazard_common.post_hit_invulnerability`) prevents the same or another hazard from hitting again for that duration.

---

## MC-01 Input Handling

**Goal:** reliable, echo-free, order-preserving press events.

- Define InputMap actions: `step`, `lean_back`, `move_left`, `move_right`, `brace`, `pause` using keys in `input.*` (D-019; replaces `hand_left`/`hand_right`/`lane_back`/`lane_front`).
- `step` (W / Up / R1 / RT / touch STEP) is a **tap**: use `event.is_action_pressed(action)` **and ignore `event.is_echo()`**. Hands alternate automatically (`side = -last_side`, first step left), so `same_hand` can no longer happen from player input. Never poll `step` (a held key must not auto-step).
- `move_left` / `move_right` (A / D / Left / Right / D-pad / left stick X / touch LEFT-RIGHT) and `lean_back` (S / Down / L1 / LT / touch LEAN BACK) are **held** and polled every frame as an axis / strength (MC-08, MC-04).
- Gamepad right trigger: treat analog value ≥ 0.5 as a step press, re-arm when < 0.3. Left trigger is an analog lean-back strength.
- Two hand presses in the same frame are processed in event order; the second will almost always be `too_fast`.
- On window focus loss or tab hidden: pause the game and clear held inputs.
- `brace` is *held* (use `is_action_pressed` / `is_action_released`).

**Acceptance:** AT-01 (hold key does not auto-step), AT-12 (focus loss pauses).

---

## MC-02 Step Judge (pure function)

**Goal:** grade each hand press.

Inputs: `side` (−1/+1), `now`, `last_step_time` (nullable), `last_side` (0 if none), `stage_cfg = stages[stage]`, `assist` flag.

```gdscript
# step_judge.gd  (class_name StepJudge, extends RefCounted)
static func grade(side: int, now: float, last_t: float, last_side: int, cfg: Dictionary, assist: bool) -> StringName:
    var wmult := Config.assist_window_mult() if assist else 1.0
    if last_side == 0:                       # first step ever / after a fall
        return Config.first_step_grade()      # step.first_step_grade → &"good"
    var dt := now - last_t
    if dt < cfg.min_interval:
        return &"too_fast"                    # rejected press, last_t NOT updated
    if side == last_side:
        return &"same_hand"                   # accepted as a weak shuffle, last_t updated
    var p0 := cfg.perfect[0] / wmult
    var p1 := cfg.perfect[1] * wmult
    var g0 := cfg.good[0] / wmult
    var g1 := cfg.good[1] * wmult
    if dt >= p0 and dt <= p1: return &"perfect"
    if dt >= g0 and dt <= g1: return &"good"
    if dt < g0:               return &"early"
    return &"late"                            # also covers dt ≥ stall_after (stalled)
```

Notes:
- `too_fast` presses do **not** update `last_t`, so spamming cannot reset the timer to create a fake "good".
- `stall_after`: if `now − last_t ≥ stall_after` the next press is graded `late` and the combo is already zero (see MC-03).
- With `assist_mode` on, `too_fast` and `same_hand` wobble kicks are disabled (MC-04) but still produce no progress for `too_fast`.

### Combo

- `combo` increments on `perfect` and `good` (`step.combo.grades_that_build`).
- Resets to 0 on `early`, `late`, `same_hand`, fall, bonk, and when idle longer than `stall_after`.
- `combo_mult = 1 + (step.combo.max_step_length_mult − 1) × min(combo, step.combo.max) / step.combo.max`

**Acceptance:** AT-02 (grading table), AT-03 (combo build/reset).

---

## MC-03 Step Execution & Movement

On a non-rejected press (`grade ≠ too_fast`) and state in {`IDLE`, `STEPPING`}:

```
distance = stages[stage].step_length
         × step.grade_step_length_mult[grade]
         × combo_mult
         × zone_mult              # pillow_pile.step_length_mult when inside slow zone, else 1.0
energy  −= stages[stage].step_energy
move baby.x by `distance` over step.step_move_duration (ease-out)
trigger limb animation for `side` (left/right arm+leg)
apply wobble effects (MC-04)
```

- If a press arrives during `STEPPING`, finish the current tween instantly (snap to target) and start the new one. No input buffering beyond this.
- Movement is blocked by static hazards (MC-09): the baby stops at the block's left edge and the bonk triggers.
- Ground friction/inertia is **not** simulated. Speed = cadence × distance. (Decision D-003.)
- Camera follows baby x with look-ahead (see `ART_AND_UI_DIRECTION.md`).

**Acceptance:** AT-04 (distance matches formula within 1 px).

---

## MC-04 Wobble Model (pure class)

State: `wobble` ∈ ℝ (roll, side to side), `wobble_vel`, plus the D-019 fore/aft axis `pitch` (+forward / −back), `pitch_vel` and `momentum` (smoothed forward speed, px/s). The baby falls when the combined tilt `√(wobble² + pitch²) ≥ fall_threshold`.

**Per-frame update** (`dt` = delta):

```gdscript
var k := cfg.instability * zone_instability_mult      # wall assist, see below
wobble_vel += k * wobble * dt                          # falls AWAY from centre (inverted pendulum)
wobble_vel += randf_range(-1.0, 1.0) * cfg.ambient_jitter * dt
wobble_vel *= maxf(0.0, 1.0 - cfg.damping * dt)
wobble     += wobble_vel * dt
```

**On a graded step** (`side`, `grade`):

```gdscript
match grade:
    &"perfect", &"good", &"early", &"late":
        wobble_vel += side * cfg.sway_per_step
        wobble     *= (1.0 - cfg.recovery[grade])      # recovery table: perfect > good > early > late
    &"same_hand":
        wobble += side * cfg.same_hand_kick            # unless assist.disable_mash_penalty
    &"too_fast":
        wobble += choose([-1, 1]) * cfg.too_fast_kick  # unless assist.disable_mash_penalty
```

**Other contributors**

| Source | Effect | Key |
|---|---|---|
| Sideways movement | `wobble_vel += lateral_norm × lateral_lean × dt` | `stages.*.lateral_lean` |
| Puddle step | any step kick (sway) multiplied | `hazards.spill_puddle.wobble_kick_mult` |
| Rug edge | non-perfect step adds kick in step direction | `hazards.rug_edge.non_perfect_wobble_kick` |
| Bonk | `pitch` kicked backward, momentum cleared | `hazard_common.bonk_wobble_kick` |
| Wall assist | `zone_instability_mult` = `rooms[].wall_assist.instability_mult` while the baby overlaps row `wall_assist.lane` | rooms JSON |
| Brace | `wobble *= exp(−brace.stabilize_rate × dt)`, velocity zeroed | `brace.stabilize_rate` |

**Pitch / momentum (D-019)** — per frame while `IDLE`/`STEPPING`:

```gdscript
momentum  += (forward_speed - momentum) * (1 - exp(-dt / movement.momentum_tau))
pitch_vel += cfg.pitch_instability * pitch * dt
pitch_vel += randf_range(-1, 1) * cfg.ambient_jitter * dt
pitch_vel -= lean_back * cfg.lean_back_rate * dt          # lean_back ∈ [0, 1] (held S / LT / touch)
pitch_vel *= maxf(0, 1 - cfg.damping * dt)
pitch     += pitch_vel * dt
```

On a graded step (perfect/good/early/late) the feet catch the body at the momentum lean point:
`target = clamp(momentum / cfg.momentum_ref_speed, 0, 1) × cfg.pitch_lean_at_ref`;
`pitch = target + (pitch − target) × (1 − recovery[grade])`, `pitch_vel *= (1 − recovery[grade])`;
`early` adds `+pitch_early_kick` to `pitch_vel`, `late` adds `−pitch_late_kick`.
So walking fast is fine while the rhythm holds, but **stopping suddenly** leaves the baby leaning forward and it topples (≈ 2 s later in stand/walk). Slow down gradually, hold lean-back, or brace. Leaning back while standing still tips the baby backward. Crawl is tuned so a sudden stop is safe. Sideways movement adds `wobble_vel += (lateral_vel / lateral_speed) × cfg.lateral_lean × dt`. A bonk kicks `pitch` back by `hazard_common.bonk_wobble_kick` and clears `momentum`. Brace decays both axes and clears momentum.

**Fall:** combined tilt ≥ `fall_threshold` → `FALLEN` (MC-05); the fall cause is logged as `<forward|backward|side>:<last_cause>`. Warning visuals at `abs(wobble) > 0.7` (UI constant defined in `ART_AND_UI_DIRECTION.md`, not balance).

**Reference behaviour** (Python mirror, 60 s, 5 seeds). A correct implementation should land in the same ballpark; use as a regression target, not an exact match:

| Behaviour | crawl falls | stand falls | walk falls |
|---|---|---|---|
| Perfect rhythm (mid-perfect-window) | 0 | 0 | 0 |
| Human jitter (σ ≈ 0.12 s) | 0 | 0 | ≈ 1 |
| Too slow (0.8 s) | ≈ 1 | ≈ 7 | ≈ 12 |
| Mash (0.10 s) | ≈ 32 | ≈ 33 | ≈ 33 |

**Acceptance:** AT-05, AT-06, AT-07.

---

## MC-05 Fall & Stun

1. `state = FALLEN`, play fall animation, camera small shake.
2. `energy −= energy.fall_cost`.
3. `combo = 0`, `wobble = 0`, `wobble_vel = 0`, `last_side = 0` (next step graded `first_step_grade`).
4. After `stages[stage].stun_after_fall` → `IDLE`.
5. Emit `fell(stage, x)` for stats.

---

## MC-06 Brace

- On `brace` pressed (not echo) while in `IDLE`/`STEPPING`: after `brace.sit_down_time` → `BRACED`.
- While braced: wobble decays (MC-04), hand and lane inputs ignored, idle drain × `energy.brace_drain_mult`.
- `brace.can_fall_while_braced = false`: the baby cannot fall.
- Hazards still hit a braced baby (static blocks/ball/vacuum/cat can reach them); a braced baby is simply a smaller, slower-reacting target. Stand-up takes `brace.stand_up_time`.
- Design purpose: reset wobble before a puddle or let a cat/vacuum pass. Not an escape from hazards.

---

## MC-07 Energy

```
energy ∈ [0, energy.max]; starts at energy.start
every frame:  energy −= energy.idle_drain_per_sec × dt × (brace ? brace_drain_mult : 1) × (assist ? assist_mode.idle_drain_mult : 1)
per step:     energy −= stages[stage].step_energy
sideways:     energy −= px_moved / 100 × energy.lateral_cost_per_100px
fall:         energy −= energy.fall_cost
hazard hit:   energy −= hazards.<type>.energy_cost
milk:         energy = min(max, energy + energy.milk_restore)
room entry:   energy = max(energy, energy.room_entry_floor)
respawn:      energy = energy.respawn_energy
```

- `energy ≤ energy.sleepy_at` → `SLEEPY`: 1.5 s yawn animation → fade → respawn (MC-12), `retries += 1`.
- Emit `energy_changed(value, max)` only when the rounded value changes (avoid per-frame UI churn).

**Budget check (from design script):** ideal run needs ≈ 40/55/80 energy in Bedroom/Hallway/Kitchen; a sloppy run needs ≈ 80/110/160. If milk placement changes, re-run the budget (see `DECISIONS.md` D-004 for the script note).

---

## MC-08 Free Lateral Movement (D-019, replaces lane switching)

- The baby's sideways position `lateral.y` (px offset from the middle row) is continuous within `movement.lateral_min_px..lateral_max_px`.
- Held `move_left` / `move_right` (axis −1..1, stick dead-zone `movement.stick_deadzone`) drive `lateral.vel` toward `axis × stages[stage].lateral_speed` with `movement.lateral_accel_px_s2`; allowed in {`IDLE`, `STEPPING`, `BONKED`}, otherwise the target is 0. Velocity stops at the edges.
- Costs `energy.lateral_cost_per_100px` per 100 px moved; leans the baby sideways (MC-04).
- Lanes remain only as **hazard/pickup rows** (`lane.y_offsets_px`): the centre lines where things are placed. Collision uses real sideways widths (D-021): a hazard or pickup covers `row_y ± lateral_width_px/2`, and the baby covers `lateral.y ± movement.baby_half_width_px`. They touch when the two ranges overlap. `current_lane` = nearest row (z-order, `lane_changed`, debug); the row band `row_y ± half the row spacing` is used only by the wall assist.
- Moving sideways does **not** consume or require a step.
- The 3D chase camera sits straight behind the baby (`view_3d.camera.yaw_deg = 0`), so A/D read as screen left/right.

**Acceptance:** AT-08.

---

## MC-09 Hazards & Zones

All hazards read their data from `hazards.<type>`. Each spawn supplies `x` and `lanes` (or `lane`) and may override `speed` / `patrol_length`. Overlap is evaluated in x-range via `Area2D`; **sideways overlap is checked in script** (D-021): the hazard covers `row_y ± lateral_width_px/2` on each listed row (the cat uses its current crossing y), against the baby's `lateral.y ± movement.baby_half_width_px`. 3D props are drawn at the same width.

| Behaviour | Types | Rule |
|---|---|---|
| `static_block` | toy_blocks, shoe_pile, chair_legs | Occupies `[x, x+width]` in listed lanes. On contact: stop at left edge, `BONKED` for `bonk_cooldown`, knockback px back, energy cost, bonk wobble kick, combo reset. |
| `slow_zone` | pillow_pile | Occupies `[x, x+length]`; `zone_mult = step_length_mult` while inside. No damage. |
| `slide_zone` | spill_puddle | Occupies `[x, x+length]`; sway/kicks × `wobble_kick_mult`; after leaving the last step in the zone, slide `slide_distance` px (cosmetic + movement). |
| `trip_zone` | rug_edge | Occupies `[x, x+length]` in all listed lanes; non-perfect steps add `non_perfect_wobble_kick`. |
| `approaching_projectile` | rolling_ball | Dormant at `x`. When baby is within `trigger_distance` (to the left) → starts rolling **left** along its lane at `speed`, despawns off-screen. Contact: bonk (cost, knockback). Tell: rumble + shadow from trigger. |
| `patrol` | robot_vacuum | Moves back and forth between `x` and `x + patrol_length` in its lane at `speed` (spawn override or `default_speed`). Contact → `SPUN` for `stun`, cost, `contact_cooldown`. Tell: hum + blinking light, constant. |
| `lane_crossing` | cat | Dormant at `x` in `from_lane`. When baby within `trigger_distance` → crosses to `to_lane` over `cross_duration` (occupies each lane it passes while there), then runs off-screen. Contact → `SPUN` (plop) for `stun`, cost. Tell: meow + tail twitch at trigger. |

**Rules**
- A static block alongside the baby (the baby is past its front face) is a side wall: sideways movement into it is refused, with no bonk.
- Hazard hits respect `hazard_common.post_hit_invulnerability` and each hazard's own `*_cooldown`.
- A moving hazard can never trigger during the first 400 px of a room.
- Resetting to a checkpoint resets all dynamic hazards after that checkpoint to dormant.

**Acceptance:** AT-09, AT-10, AT-11.

---

## MC-10 Pickups

- `milk_bottle`: on baby overlap in x and sideways (`row_y ± pickups.milk_bottle.lateral_width_px/2`, D-021) → restore energy (MC-07), play pop, despawn. Persist as collected until the baby respawns at a checkpoint **before** it; then it reappears.
- `pacifier` (stretch, M5+): sets `shield = 1`; next hazard hit costs no energy, no knockback; cleared on use.
- Pickup radius: `pickups.<type>.pickup_radius` (x-distance).

---

## MC-11 Transition Events (Pull-up, Let-go)

Defined at `rooms[].transition_event_at_entry = { event, x }` with parameters at `transition_events.<event>`.

**Rhythm sequence algorithm**

```
on baby reaching room-local x == event.x:
    state = EVENT; show prompt; progress = 0; last_side = 0; last_t = null
on hand press (side, now):
    if last_side == 0:                         # first press always valid
        progress += 1
    else if side != last_side and abs((now - last_t) - target_interval) <= tolerance:
        progress += 1
    else:
        progress = max(0, progress - fail_regress); play wobble sfx
    last_side = side; last_t = now
    if progress >= sequence_length: complete()
complete():
    energy −= energy_cost
    stage = grants_stage        # update stage-dependent config
    state = IDLE; play stand-up/let-go animation; emit stage_changed
```

- Idle drain continues; **no timeout** — a player may stop and think, but energy keeps draining (this is the tension).
- No hazards may be active within 400 px of the event (level rule).
- If the player respawns at room entry, the event replays.

**Acceptance:** AT-13.

---

## MC-12 Rooms, Checkpoints, Respawn

- Build the world by iterating `rooms[]`, accumulating `start_x`.
- Camera limits: `[0, total_length]`.
- Checkpoint list per room (room-local x). Crossing a checkpoint sets `last_checkpoint = {room, x}`.
- Entering a new room (crossing `start_x`) applies `energy.room_entry_floor` and swaps stage config **only if** the room has no entry event; otherwise stage upgrades on event completion.
- **Stage at x:** `stage = room.stage` if `x ≥ event.x` or no event, else the previous room's stage (bedroom: `crawl`).
- **Respawn:** reposition baby at checkpoint x, lane 1, `stage = stage_at(x)`, `energy = energy.respawn_energy`, `wobble = 0`, `combo = 0`, reset dynamic hazards after checkpoint, restore uncollected-since-checkpoint milk, fade in.
- Time keeps running during retries; `retries` counter shown on results.

---

## MC-13 Goal & Results

- `rooms[last].goal = { x, trigger_radius }`. On baby within radius → `HUGGED`: disable input, auto-step to parents, play hug animation, stop timers.
- Compute stars (`scoring.*`). Show results: `scoring.display`.
- Buttons: *Play again* (full reset), *Quit to title*.

---

## MC-14 Audio Compass (feedback only)

- Every `random(audio_compass.call_interval_sec)` seconds play one parent call.
- `t = clamp(1 − dist_to_goal / audio_compass.audible_start_distance, 0, 1)`.
- Bus volume: `lerp(volume_db_far, volume_db_near, t)`.
- Low-pass cutoff (Hz): `lerp(lowpass_hz_far, lowpass_hz_near, t)`.
- Crossing into a new room (door open) adds `door_open_clarity_bonus_db` for 3 s.
- Mechanical effect: **none** (`audio_compass.mechanical_effect`).

---

## 2. Events / Signals (EventBus autoload)

| Signal | Args | Emitted by | Used by |
|---|---|---|---|
| `step_taken` | side, grade, combo | Baby | Audio, VFX, HUD |
| `wobble_changed` | value | Baby | Sprite tilt, vignette, debug |
| `fell` | stage, x | Baby | Stats, camera |
| `bonked` | hazard_type | Baby | Stats, SFX |
| `energy_changed` | value, max | GameState | HUD |
| `stage_changed` | stage | Baby | Config cache, animation set, music layer |
| `lane_changed` | lane | Baby | Z-sort, shadow |
| `milk_collected` | count | Pickup | HUD, stats |
| `checkpoint_reached` | room, x | World | GameState |
| `sleepy` / `respawned` | — | GameState | Fade, stats |
| `goal_reached` | — | World | Results |

---

## 3. Edge Cases

| Case | Expected behaviour |
|---|---|
| Both hands pressed same frame | First processed normally, second is `too_fast` |
| Hand pressed during FALLEN/BONKED/SPUN | Ignored (no wobble kick, no "too fast") |
| Brace pressed during pull-up/let-go | Ignored |
| Fall while in puddle | Slide cancelled |
| Energy hits 0 during EVENT | `SLEEPY`; event state discarded |
| Milk picked while at max energy | Still consumed; energy capped |
| Hazard hit while lane-changing | Check both lanes (MC-08); apply one hit only |
| Pause mid-step | Tweens and timers pause; resume exactly |
| Alt-tab on web | Auto-pause |
| Lane press at lane 0/2 edge | Ignored, no cost |

---

## 4. Acceptance Tests (manual + headless where possible)

| ID | Test | Pass condition |
|---|---|---|
| AT-01 | Hold `D` for 3 s | Exactly 1 press registered |
| AT-02 | Feed judge: `dt` = 0.10 / 0.20 / 0.30 / 0.45 / 0.65 / 1.20 in crawl (alternating hands) | `too_fast` / `early` / `good` / `perfect` / `good` / `late` (per crawl windows) |
| AT-03 | 10 perfect alternating steps, then 1 same-hand | combo grows to 10 then resets to 0 |
| AT-04 | One perfect step at combo 0 in each stage | Moves `step_length` px ±1 |
| AT-05 | Scripted perfect rhythm for 60 s in each stage | 0 falls |
| AT-06 | Scripted mash (0.1 s) in walk | ≥ 20 falls in 60 s |
| AT-07 | Scripted 0.8 s rhythm in walk | ≥ 5 falls in 60 s |
| AT-08 | Press lane key 3× fast | Only 1 change happens; energy −0.5 once |
| AT-09 | Walk into toy blocks in same lane | Stops at edge, energy −6, bonk state 0.6 s |
| AT-10 | Same hazard in different lane | No collision |
| AT-11 | Vacuum contact | −10 energy, 1.2 s stun, no repeat hit within 1 s |
| AT-12 | Alt-tab / blur | Pause appears, no steps register |
| AT-13 | Pull-up: 6 correct alternations at ~0.5 s | Stage becomes `stand`, energy −6 |
| AT-14 | Reach 0 energy in Hallway | Respawn at hallway start, energy 60, retries = 1 |
| AT-15 | Finish with 0 retries, 6 falls+bonks, 200 s | 3 stars |

---

## 5. Debug Overlay (`F1`, dev builds only)

Show: stage, state, lane, wobble, wobble_vel, combo, last grade, last dt, energy, world x, room, fps. Hotkeys: `F2` +25 energy, `F3` teleport to next room start, `F4` toggle assist, `F5` reload JSON.
