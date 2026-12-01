# Baby First Step — Game Design Document (Core)

> **Status:** v1.0 (design complete, implementation not started)
> **Owner:** Ryan · **Last updated:** 2026-12-01
> **Source of truth for numbers:** `data/balance_and_levels.json`. This document explains *why*; the JSON says *how much*.
> **Rules-level detail:** `docs/mechanics/MECHANIC_CORE_LOOP.md`.

---

## 1. Overview

| Field | Value |
|---|---|
| Title (working) | Baby First Step |
| Jam theme | **"Back to Basic"** |
| Genre | Physics-flavoured rhythm-skill game / "QWOP-lite" obstacle crawl |
| Perspective | 2D side view with **3 depth lanes** (back / middle / front) |
| Platform | PC browser (itch.io Web export) first, desktop second |
| Engine | Godot 4.x, GDScript (see `TECH_STACK.md`) |
| Players | 1 |
| Session length | Ideal run ~60–75 s; expected first clear 2.5–5 min |
| Input | 2 "hand" buttons + lane keys + brace (keyboard or gamepad) |

**Pitch (2 sentences).** *Baby First Step* is a physics-feel game where you crawl, then stand, then walk using deliberately wobbly two-button controls, dodging a house full of hazards while hunting for milk to keep your energy up. The goal is simple: reach your parents' arms before you fall asleep.

**One-line hook.** *The hardest thing you'll ever do is something you already did once: take your first steps.*

---

## 2. Design Pillars

1. **Wobbly but fair.** Controls are clumsy on purpose, but every fall must be traceable to a player mistake (wrong hand, bad rhythm, wrong lane). Never random.
2. **Back to basic, literally.** The whole game is "alternate two buttons". New difficulty comes from *balance*, not new buttons. Three stages (crawl → stand → walk) are the progression.
3. **Cute chaos, readable at a glance.** A house at baby scale: everything is huge, friendly-looking and funny when it goes wrong. Every hazard has a silhouette, a colour and a *tell* (sound or motion) before it hurts.
4. **Short and replayable.** A run is 1–5 minutes. Failure is quick and cheap (retry from checkpoint); mastery is visible (combo, stars, time).

**Anti-pillars (things we will *not* do):** no combat, no text-heavy tutorial, no inventory, no upgrades, no stairs/multi-floor, no random death.

---

## 3. Player Fantasy & Emotional Arc

*"I am tiny, the world is enormous, and I really, really want to reach Mama and Papa."*

| Phase | Feeling | Driven by |
|---|---|---|
| Bedroom (crawl) | Cozy, learning, small wins | Safe controls, gentle hazards, first milk |
| Hallway (stand) | Wobble anxiety, "I'm up!" pride | Pull-up event, wall assist, slippery floor |
| Kitchen & Living Room (walk) | Tense, chaotic, determined | Hard balance, fast vacuum, cat, long stretch |
| Goal | Relief + warm payoff | Parents' voice gets clearer, hug cutscene, "first steps" photo |

---

## 4. Theme Fit — "Back to Basic"

- **Literal:** the most basic human skill — learning to move.
- **Mechanical:** one rhythmic step tap plus free sideways movement and a lean-back; the "game" is mastering that basic rhythm while keeping balance side-to-side and front-to-back under pressure (`D-019`).
- **Aesthetic:** simple shapes, warm flat colours, no UI clutter.

---

## 5. Core Loop

**Moment-to-moment (every ~0.5 s):** press the *opposite* hand button at the right rhythm → baby steps forward, wobble stays low, combo grows.

**Room loop (~20–40 s):** read the lane ahead → choose a lane → keep rhythm → grab milk when the risk is worth it → handle hazard → reach next room.

**Session loop (~1–5 min):** Bedroom → Hallway (pull-up) → Kitchen & Living Room (let-go) → parents. Fall asleep (energy 0) → retry from last checkpoint with a small energy refill.

```
 press alternate hand ──► step (distance by grade+combo) ──► energy −
        ▲                         │                              │
        │                 wobble kick / recovery                 ▼
   read hazards ◄── lane choice ◄─┘                      milk +  / Sleepy ✕
```

---

## 6. Controls

| Action | Keyboard (A) | Keyboard (B) | Gamepad |
|---|---|---|---|
| Left hand | `A` | `←` | L1 / LT |
| Right hand | `D` | `→` | R1 / RT |
| Lane toward back (wall) | `W` | `↑` | D-pad up / stick up |
| Lane toward front (camera) | `S` | `↓` | D-pad down / stick down |
| Brace (sit & steady) | `Space` | `Space` | A |
| Pause | `Esc` | `Esc` | Start |

Both keyboard schemes are active simultaneously. Touch controls are **out of scope**.

---

## 7. Systems Summary

Full rules and formulas are in `MECHANIC_CORE_LOOP.md`. Summary:

| ID | System | In one line |
|---|---|---|
| MC-02 | **Step rhythm** | Alternating hands at the right interval = good steps. Same hand twice or mashing = wobble. |
| MC-04 | **Wobble** | Hidden balance value acting like an inverted pendulum; too much → fall. Baby visibly tilts. |
| MC-07 | **Energy** | Drains per step and over time; milk restores; 0 = "Sleepy" (fail). |
| MC-08 | **Lanes** | 3 depth lanes; hazards occupy lanes. Switching lanes costs energy and adds a little wobble. |
| MC-09 | **Hazards** | 9 types, each with a tell and a counter. |
| MC-06 | **Brace** | Hold to sit and steady wobble. Safe but stationary (idle drain continues, reduced). |
| MC-11 | **Transition events** | Pull-up (crawl→stand) and Let-go (stand→walk): a short rhythm test. |
| MC-14 | **Audio compass** | Parents' calls get louder/clearer as you approach. *Feedback only, no gameplay effect.* |

**Stage progression**

| Stage | Where | Feel | Step length | Balance difficulty |
|---|---|---|---|---|
| Crawl | Bedroom | Stable, slow | short | very low (wobble almost never matters) |
| Stand | Hallway | Wobbly, cautious | shortest | medium; **wall assist** in back lane halves instability |
| Walk | Kitchen & Living | Fast but fragile | longest | high; slow or sloppy rhythm punishes |

Design reason: speed and risk grow together, so later rooms are both *faster* and *less forgiving* without adding inputs.

---

## 8. World & Level Design

**Route (1 floor, no stairs):** Bedroom → Hallway → Kitchen & Living Room (open plan) → Parents.

| Room | Length (px) | Stage | Entry event | Teaches |
|---|---|---|---|---|
| Bedroom | 3000 | Crawl | — | Rhythm, lane switching, milk, "bonk", slow zone, rolling ball |
| Hallway | 2400 | Stand | Pull-up | Wall-assist lane trade-off, vacuum patrol, puddle vs shoes dilemma, cat |
| Kitchen & Living | 4800 | Walk | Let-go | Everything combined; long stretch; checkpoint mid-room; goal |

Total ≈ 10,200 px. Exact spawn lists: `balance_and_levels.json → rooms[].spawns` (room-local x).

**Level-design rules**
1. **First 400 px of every room is hazard-free** (event or breathing room).
2. **Every hazard cluster has at least one passable lane.** Never block all three lanes except zone hazards (rug edge) that are designed to be survivable.
3. **Teach → test → twist.** Each hazard type appears first alone, then combined.
4. **Milk is bait.** Place it in the lane next to danger (risk/reward), but never *behind* a block with no way to reach it.
5. **Tells ≥ 1.2 s before contact** at expected speed (sound + visual).

**Difficulty curve (qualitative)**

```
difficulty
   ▲                                       ╱ kitchen
   │                         ╱‾‾‾‾‾‾‾‾‾‾‾‾╱   (+checkpoint at 2500)
   │               ╱‾‾‾‾‾‾‾‾╱ hallway
   │ ‾‾‾‾‾‾‾‾‾‾‾‾‾╱ bedroom
   └────────────────────────────────────────► distance
```

### Hazard roster

| Hazard | Behaviour | Tell | Counter | Cost on hit |
|---|---|---|---|---|
| Toy blocks | Static block in listed lanes | Bright colours, big silhouette | Change lane | energy −6, knockback, short bonk |
| Shoe pile | Static block (light) | Brown pile + smell lines | Change lane | −3, light knockback |
| Chair legs | Static, multi-lane | Tall brown legs | Change lane | −6 |
| Pillow pile | Slow zone (×0.6 step length), harmless | Soft puffy shape | Avoid or accept slow | none |
| Spill puddle | Slide zone: wobble kicks ×2 while stepping | Glossy blue, sparkle | Avoid lane or brace before entry | wobble + slide |
| Rug edge | Trip zone: any non-perfect step kicks wobble | Rug border, raised edge | Keep rhythm perfect | wobble |
| Rolling ball | Starts rolling toward you when you get close, in its lane | Rumble + ground shadow | Change lane | −7, knockback |
| Robot vacuum | Patrols a segment of one lane | Motor hum, blinking light | Time it / change lane | −10, 1.2 s spin-out |
| Cat | Crosses lanes once, triggered by proximity | Meow + tail twitch | Wait (brace) or pick far lane | −4, 0.8 s plop |

### Pickups

| Pickup | Effect | Tier |
|---|---|---|
| Milk bottle | +25 energy | Must |
| Pacifier | Absorbs next hazard hit | Could (stretch, M5+) |

---

## 9. Win / Lose, Checkpoints, Scoring

- **Win:** reach the parents' arms (goal trigger in Kitchen & Living Room) → hug cutscene → results.
- **Lose ("Sleepy"):** energy hits 0 → baby nods off → fade → respawn at last checkpoint with energy = 60 (`energy.respawn_energy`), `retries += 1`. There is no game-over screen; failing is a short interruption.
- **Falls & bonks** do not end the run; they cost time, energy and combo.
- **Checkpoints:** start of each room, plus Kitchen & Living at 2500 px. Entering a new room lifts energy to at least 50 (`room_entry_floor`).
- **Stars:** ★ reach parents · ★★ no Sleepy retries · ★★★ no retries, ≤ 8 falls+bonks, ≤ 240 s.
- **Results screen:** time, falls, bonks, milk collected, retries, stars.

### Tuning targets (to verify in playtests)

| Metric | Target |
|---|---|
| Ideal run (perfect play) | 60–75 s |
| First clear (new player) | 2.5–5 min |
| First-attempt clear rate | 40–60 % |
| Average falls per run (new player) | 4–10, mostly in the Kitchen |
| Time to first fall (new player) | > 30 s (not in crawl stage) |

Design-time simulation (Python mirror of the wobble rules, 60 s per case, 5 seeds):

| Player behaviour | Crawl | Stand | Walk |
|---|---|---|---|
| Perfect rhythm | 0 falls | 0 | 0 |
| Human-like jitter | 0 | 0 | ~1 / min |
| Too slow (0.8 s) | ~1 | ~7 | ~12 |
| Sloppy (0.2–1.1 s random) | 0 | 1–2 | 7–8 |
| Mashing (0.10 s) | ~32 | ~33 | ~33 |

Energy-budget estimate (take all milk): good player finishes with ~65 energy to spare; perfect player is never at risk; a sloppy player runs dry in the Kitchen — which is the intended place for milk to matter. Values will change after playtests; keep this table updated in `DECISIONS.md` when tuning.

---

## 10. UI / HUD (summary — details in `ART_AND_UI_DIRECTION.md`)

- **Energy:** a milk bottle icon that drains (top-left).
- **Balance:** diegetic — baby sprite tilts and sweats; screen edge vignette pulses at |wobble| > 0.7. No numeric meter in release builds (debug overlay only, `F1`).
- **Combo:** heart-beat icon with count at ≥ 3.
- **Parents distance:** small heart that pulses faster as you approach (optional, mirrors the audio compass).
- **Prompts:** only for the two transition events and first-time lane hint. No text walls.

---

## 11. Audio Design (summary)

| Layer | Content |
|---|---|
| Music | One warm, light loop (ukulele/music-box feel), 3 intensity layers: bedroom (calm), hallway (+ percussion), kitchen (+ bass). |
| Step SFX | Different for crawl (soft pat), stand (pit-pat), walk (tapping); pitch-up on Perfect, dull on early/late. |
| Hazard tells | Rumble (ball), hum (vacuum), meow (cat), squeak (toys), splash (puddle). |
| Parents | "Come on, you can do it!" in gibberish-friendly voice clips every 6–9 s, volume + low-pass tied to distance. |
| UI | Soft pop for milk, giggle on Perfect streak, sleepy yawn on Sleepy. |

---

## 12. Onboarding (no tutorial screens)

1. Title screen shows the controls as two big hand icons.
2. First 400 px of the Bedroom is empty; icons `A` / `D` pulse alternately above the baby until 4 valid steps.
3. First toy block at x = 700 is in lane 1 only; a one-time arrow hint shows lane keys.
4. Pull-up and Let-go events show a single prompt line.
5. Everything else is learned by doing.

---

## 13. Accessibility

- **Assist mode (Should):** windows ×1.5, no mash penalty, half idle drain (`assist_mode` in JSON).
- No reliance on colour alone: hazards differ by shape and icon.
- Screen shake and vignette can be turned off in the pause menu.
- Remappable keys are **Won't** for the jam.
- Subtitles for parent voice (short captions) — Could.

---

## 14. Scope (MoSCoW) and Cut Order

| Tier | Items |
|---|---|
| **Must** | Step rhythm + grading, wobble + fall, energy + milk, 3 rooms, lanes, toy blocks/shoes/puddle/pillow/ball/vacuum, pull-up + let-go events, checkpoints, goal + results, basic SFX + music, Web export |
| **Should** | Cat, rug edge, chair legs, audio compass + low-pass, combo juice, assist mode, stage-specific animation, star rating |
| **Could** | Pacifier pickup, subtitles, polaroid ending art, two parent reactions, leaderboard-less "best time" via local storage |
| **Won't** | Multiple floors/stairs, multiplayer, remapping, touch controls, procedural levels, story dialogue |

**Cut order if time runs out (cut first → last):** pacifier → subtitles → assist mode → rug edge → cat → chair legs → rolling ball → combo visuals → audio low-pass.
Never cut: lanes, energy/milk, wobble, vacuum, puddle, events.

---

## 15. Risks & Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Wobble feels random/unfair | Core fun lost | Pure-function wobble model, debug overlay, visible tilt + warning at 0.7, sim-verified numbers |
| Controls feel bad on web (key repeat, focus) | Frustration | Ignore echo events, pause on focus loss, test in browser at M3 not M5 |
| Scope creep (art, extra hazards) | Miss deadline | Cut order above; **First Playable at end of M3** is a hard checkpoint |
| Rhythm window too tight for casual players | Rage quit | Assist mode, first-clear target, generous crawl stage |
| Lane switching confusing | Misreads | Lane y-offsets + shadows + z-sorting; first-time hint |
| Art production time | Not finishing | Flat vector shapes, limited palette, procedural limb animation |

---

## 16. Playtest Plan

1. **Self-test** after M1 (grey-box): can you do 60 s of perfect rhythm in crawl without falling? Does mashing punish?
2. **Friend test ×3** after M3 (First Playable): watch silently; record where they fall, when they get confused, total time.
3. **Tuning pass** in M5: adjust only via `balance_and_levels.json`; log each change in `DECISIONS.md`.

Questions to answer: *Do players understand "alternate hands" without text? Do they notice the lane keys? Is the Kitchen fair?*

---

## 17. Glossary

| Term | Meaning |
|---|---|
| Step | One valid hand press that moves the baby |
| Grade | perfect / good / early / late / same_hand / too_fast |
| Wobble | Hidden balance value in [−1, 1]; ±1 = fall |
| Bonk | Collision with a static hazard |
| Sleepy | Energy reached 0; fail state |
| Brace | Sit down to steady wobble |
| Lane | One of 3 depth rows on the floor |
| Room-local x | X coordinate measured from the room's left edge |

---

## 18. Open Questions

1. Jam deadline and submission rules (affects scope preset in `PLAN.md`).
2. Art source: hand-drawn vector, asset pack, or AI-generated — decide at M0 (see `ART_AND_UI_DIRECTION.md` §10).
3. Audio source: free-licence packs vs. self-made — decide at M4.
4. Exact Godot version installed (record in `STATE.md`).
