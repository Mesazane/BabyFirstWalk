# Art & UI Direction — Baby First Step

> Goal: **cute, warm, instantly readable.** Production must be cheap: low-poly 3D (primitives + CC0 Kenney models), a small palette, procedural limb animation.
>
> **Since D-017 (2026-12-01) the game renders in 3D third-person** with a 45° chase camera. The 2D sim and its paper-cutout nodes still exist but are hidden; all 3D values live in `view_3d` in `data/balance_and_levels.json`.

## 1. Visual Pillars

1. **Baby-scale world.** Furniture is scaled ~1.9× Kenney size against a 0.77 m baby, so beds, sofas and chairs tower over Bean. *(Was: camera at baby eye-level, 2D.)*
2. **Soft low-poly look.** Flat-coloured primitives and Kenney models, matte materials, one warm sun with soft shadows plus blob shadows under moving things. *(Was: flat paper-cutout 2D, D-011.)*
3. **Readability over detail.** Hazards must be recognisable from silhouette and colour at 1280×720 in under 0.3 s.
4. **Warm, safe tone.** Even failure (fall, sleepy) is funny and soft, never scary.

## 2. Palette

| Role | Hex | Use |
|---|---|---|
| Wall cream | `#FFF4E0` | Backgrounds |
| Wall accent (per room) | Bedroom `#BFE3F5`, Hallway `#F8D9A8`, Kitchen `#CDEBC0` | Room identity |
| Floor wood | `#E8B98A` | Playable floor (lane bands slightly alternate `#E8B98A` / `#E2B080`) |
| Baby skin | `#F6C9A8` | Baby |
| Baby romper | `#8FD6C2` | Baby (distinct from every hazard) |
| Milk bottle | `#FFFFFF` + cap `#6EC1E4` | Pickup; glow `#FFFFFF` 40 % |
| Toy red | `#E8575A` | Blocks |
| Toy yellow / blue | `#F5C84C` / `#5C8DE6` | Blocks variation |
| Puddle blue | `#5CB8E6` | Spill (glossy highlight `#E6F6FF`) |
| Vacuum body | `#4A4E5A` + light `#B6E36B` | Robot vacuum |
| Cat orange | `#F2A04B` | Cat |
| Shoes brown | `#8C5A3C` | Shoe pile |
| Pillow lavender | `#C9B6E4` | Pillow pile |
| Rug accent | `#D9726A` with cream stripe | Rug edge |
| UI text / outline | `#4A3428` | All text |
| Danger warning | `#FF6B6B` | Wobble vignette, energy low |

Rule: **gameplay objects are saturated; background is pastel and desaturated** so lanes read clearly.

## 3. Camera & Composition

**3D (current, D-017)** — `view_3d.camera`:

- `ChaseCamera3D` behind and above the baby: pitch 45° down, yaw 40° toward the front (+Z) side, distance 3.6 m, FOV 55°.
- The yaw keeps lanes readable: lane 0 (W, wall side) is higher on screen than lane 2 (S, camera side).
- Look-ahead 1.4 m along the run direction, half lane-follow on Z, exponential smoothing (`follow_smooth` 6).
- World mapping: 200 px = 1 m along X; lanes 0.9 m apart on Z (back wall = −Z). Three floor bands with edge lines.
- Nothing tall stands on the front (camera) side or crosses the lanes: doorways are wall stubs only, no lintels.
- Screen shake on fall/bonk/spin via camera `h_offset`/`v_offset` (≤ 0.06 m, 0.2 s), toggleable.

The old 2D view (flat paper-cutout art, Camera2D) was removed in `D-020`; the game renders in 3D only. The sim still uses px units and hazard-row y-offsets −70 / 0 / +70 px.

## 4. Characters

### Baby ("Bean")

- Size ≈ 0.45 m tall crawling, ≈ 0.77 m standing (3D). *(2D: ≈ 120 px / 150 px.)*
- **Rig (procedural, no skeletal tool required):** head, torso, left arm, right arm, two-part legs, diaper, hair tuft. In 3D these are primitive meshes in `scenes/view3d/baby_3d.tscn`; `Baby3D` copies the `LimbRig` values every frame (swings, bounce, spin, nod, pose, stage, wobble).
- **3D poses:** crawl = torso tipped forward, hands and knees on the floor; stand = upright, arms raised to hold on; walk = upright, arms out; wobble = sideways roll (`wobble × 18°`); fallen = tipped onto the side; bonked = lean back, hand on head, stars; spun = stars + spin; braced/sleepy = sitting (Zzz label when sleepy); hugged = arms forward. Expressions scale the eyes.
- **Procedural animation** (driven by `step_taken(side, grade, combo)` and `wobble_changed`):
  - Left press → left arm + opposite knee swing forward 0.15 s; right press mirrors.
  - Body tilt = `wobble × 18°` (max), with a small overshoot tween on step.
  - Perfect grade: tiny bounce + sparkle; early/late: head wobble; same_hand: face-plant lean.
  - Stage sets: *crawl* (hands + knees), *stand* (upright, arms up holding on), *walk* (upright, arms out).
- Expression swaps: neutral, focused (combo ≥ 5), worried (|wobble| > 0.7), dizzy (spun), sleepy (energy < 20 / Sleepy), happy (hug).
- Required poses: idle ×3 stages, step L/R ×3, fall, bonk, spun, brace-sit, pull-up (2 frames), let-go (2 frames), sleepy, hug.

### Parents

- Only seen at the goal: Mama and Papa (Kenney Mini Characters, CC0, D-018) facing the baby, `idle` until the hug, then `emote-yes` with floating hearts. In earlier rooms they exist **only as voice** (and a warm light glow from the far door in the final room).

### Cat

- Kenney Cube Pets cat (CC0, D-018): `idle` with a red "!" tell, then `walk` while crossing lanes. Its texture keeps Kenney's colours rather than palette orange.

## 5. Environments (per room)

| Room | Mood | Set dressing (background) | Floor | Light |
|---|---|---|---|---|
| Bedroom | Calm, blue-ish | Cot bars, mobile toy, bookshelf, window with morning light | Soft play mat squares | Cool morning |
| Hallway | Narrow, warm | Family photos, shoe rack, coat hooks, door frames; **handrail/wall at lane 0** | Long runner rug | Warm lamp |
| Kitchen & Living | Busy, bright | Fridge, table + chair legs (foreground), sofa, TV glow, plants; parents' corner with warm light | Tiles → wood | Daylight + warm goal glow |

Room transitions: a visible doorway frame at each boundary; entering shows a 1.5 s room-name toast.

## 6. Hazard & Pickup Readability

Each hazard has **shape + colour + tell**:

| Hazard | Shape language | Tell |
|---|---|---|
| Toy blocks | Stacked squares/triangles, red/yellow/blue | Squeak animation on approach (idle wiggle) |
| Shoe pile | Brown low mound with stink lines | Stink lines wave |
| Chair legs | Tall dark-brown vertical rectangles, foreground-scaled | None needed (static, large) |
| Pillow pile | Lavender rounded blob | Soft bounce when baby enters |
| Spill puddle | Flat blue ellipse with white highlight | Glints; splash when stepped on |
| Rug edge | Raised border strip with fringe | Edge shadow |
| Rolling ball | Striped red/white circle, 80 px | Rumble SFX + ground shadow growing; motion lines |
| Robot vacuum | Charcoal disc with lime blinking light | Hum; light blink; patrol bounds shown by faint floor line |
| Cat | Orange silhouette | Meow + "!" bubble above the cat 0.5 s before crossing |
| Milk bottle | White bottle, blue cap, gentle bob | Sparkle every 2 s; always readable against floor |

Never use the baby's romper colour (`#8FD6C2`) on a hazard.

## 7. UI / HUD

**Principles:** minimal, diegetic where possible, large touch-free targets, text ≥ 28 px at 720p.

| Element | Location | Behaviour |
|---|---|---|
| Energy (milk bottle fill) | Top-left | Bottle drains; shakes + turns `#FF6B6B` < 25 %; refills with pop animation on milk |
| Combo (heart + number) | Top-right | Visible at combo ≥ 3; pulses on each perfect step |
| Parent distance heart | Bottom-centre | Small; pulses faster as the baby approaches (mirror of audio compass); can be hidden |
| Wobble warning | Whole screen | Edge vignette alpha ramps 0→0.5 for `|wobble|` 0.7→1.0; baby sweat drops |
| Prompts | Centre-above baby | `A` / `D` hand icons pulse alternately (first steps); lane arrow hint once; event prompts for Pull-up/Let-go |
| Room toast | Top-centre | "Bedroom", "Hallway", "Kitchen & Living Room", 1.5 s |
| Event progress | Above baby | 6 or 8 small hearts fill during Pull-up/Let-go |
| Debug overlay | Top-left (F1) | Dev only |

Screens: **Title** (logo, Play, Assist toggle, controls icons, "Click to start" for web) → **Gameplay** → **Pause** (resume, assist, shake toggle, volume, quit) → **Sleepy** (soft fade + "Zzz…" + auto-respawn) → **Results** (polaroid-style card: time, falls, bonks, milk, retries, stars; Play again / Title).

Typography: rounded sans (Fredoka / Baloo 2, SIL OFL). Outline `#4A3428` 3 px, fill white or cream. Numbers monospaced-ish for stability.

Input glyphs: simple key caps `A` `D` `W` `S` `Space` and gamepad icons (L1/R1/A) shown according to last-used device.

## 8. VFX & Juice List

| Trigger | Effect |
|---|---|
| Perfect step | Tiny sparkle at hand, +pitch step SFX |
| Combo ≥ 5 | Heart trail behind baby |
| Wobble > 0.7 | Sweat drops, vignette, tilt jitter |
| Fall | Squash, dust puff, "boing", 6 px shake |
| Bonk | Star ring over head, bump SFX |
| Spun (vacuum/cat) | Spiral eyes, 720° spin tween |
| Puddle | Splash particles, slide streaks |
| Milk | Pop, sparkle, bottle refill wobble |
| Sleepy | "Zzz", slow fade to cream |
| Room entry | Door light sweep + toast |
| Goal | Hearts burst, polaroid flash |

## 9. Asset Checklist (priority order)

| ID | Asset | Tier | Notes |
|---|---|---|---|
| A-01 | Baby rig parts (crawl set) | P0 | Coloured shapes OK for M1 |
| A-02 | Floor lane strips + shadows | P0 | |
| A-03 | Milk bottle | P0 | |
| A-04 | Toy blocks, shoe pile, chair legs | P0 | |
| A-05 | Puddle, pillow, rug edge | P0 | |
| A-06 | Robot vacuum | P0 | |
| A-07 | Room backgrounds ×3 (3 layers each) | P1 | Reuse props, recolour |
| A-08 | Baby stand/walk sets | P1 | Re-pose same parts |
| A-09 | Rolling ball, cat | P1 | |
| A-10 | Parents (hug scene) | P1 | |
| A-11 | HUD icons (bottle, heart, combo) | P1 | |
| A-12 | Title logo, results polaroid frame | P2 | |
| A-13 | VFX sprites (sparkle, stars, dust, Zzz) | P2 | Small particles |

## 10. Sourcing Plan (decide at M0, log in DECISIONS.md)

| Option | Pros | Cons |
|---|---|---|
| **A. Own flat vector shapes** (Godot `Polygon2D` / SVG from Inkscape or Figma) — *recommended* | Fast, consistent, easy to recolour, matches procedural animation | Needs a little design time |
| B. AI-generated sprites + cleanup | Quick variety | Style drift, cutout/rigging effort, licence checks |
| C. CC0 packs (e.g. Kenney) mixed with own shapes | Fast props | Style may clash with baby rig |

**Chosen (D-017/D-018):** 3D primitives in the palette for the baby and gameplay props, plus option C (Kenney CC0 3D models) for furniture, the cat and the parents. Prop nodes keep asset IDs (`A-04_toy_blocks`, `A-06_robot_vacuum`…).

**Rule for agents:** until real art exists, use **coloured rectangles/ellipses named with final asset IDs** (`A-04_toy_blocks`). Swapping in art must not change code.

## 11. Accessibility in Art/UI

- Hazard identification never relies on colour alone (shape + icon + tell).
- Wobble warning has three channels: tilt, sweat, vignette (+ optional controller rumble).
- Option to disable screen shake, vignette pulses and flashing sparkles.
- Minimum contrast 4.5:1 for all UI text against its background.
