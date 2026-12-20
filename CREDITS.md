# Credits — Baby First Step

## Third-party assets

All third-party assets are **CC0 1.0 (public domain)**. Credit is not required, but given gladly.

| Pack | Author | Licence | Used for | Location |
|---|---|---|---|---|
| Furniture Kit (2.0) | Kenney — www.kenney.nl | CC0 1.0 | House props (kitchen, hallway: kitchen units, rugs, plants, boxes…) | `assets/models/kenney_furniture/` |
| Tiny Treats – Fun Playground (1.0, free) | Isa Lousberg — www.isalousberg.com (tinytreats.itch.io/fun-playground) | CC0 1.0 | Playgroup level: slide, swings, seesaw, merry-go-round, sandboxes, spring horses, monkey bars, picnic table, trees, tyres, stumps, sandcastle, bucket (D-048) | `assets/models/playground/` (licence: `License.txt`) |

The pack folder keeps its original `License.txt`.

## Baby "Bean" model — source and licence TO BE CONFIRMED

`assets/models/baby/baby_bean.glb` was made from `Bayi.fbx`, supplied by the project owner. Its skeleton looks like a MakeHuman "game engine" rig, but neither the origin nor the licence has been verified. **Confirm both and update this entry before publishing a build** (the CC0 statement above does not cover this model). The skin, eye and clothing textures were generated for this project.

## Mama model — source and licence TO BE CONFIRMED

`assets/models/mom/mom.glb` was made from `low_poly_girl .glb`, supplied by the project owner (its origin and licence have not been verified). Changes for this project: hat and gloves removed, outfit repainted (sweater, skirt, apron, slippers), hair switched to alpha clip, unused animations dropped, and two kneeling animations added (`mom_idle`, `mom_hug`). **Confirm the source and licence, and add any required attribution, before publishing a build** (the CC0 statement above does not cover this model).

## House-mode room and golden-item models — source and licence TO BE CONFIRMED

`assets/models/rooms/low_poly_bedroom_parent.glb` and `low_poly_living_room.glb` were copied unchanged from `../AssetTransit/Rooms/`; the project owner's `../Credits.txt` points to https://skfb.ly/6UUDT (parents' bedroom) and https://skfb.ly/6CNHV (living room). `assets/models/gold/pacifier_emas.glb` and `sepatu_bayi_emas.glb` were supplied by the project owner. **Confirm the licences and add the required attribution before publishing a build** (the CC0 statement above does not cover these).

## Mochi the cat and the milk bottle — source and licence TO BE CONFIRMED

`assets/models/cat/cat.glb` is `../AssetTransit/cat_rigged.glb` copied unchanged (the coat colours come from `shaders/cat_coat.gdshader`); the project owner's `../Credits.txt` lists the cat at https://skfb.ly/6VG9n. `assets/models/milk/milk_bottle.glb` is `../AssetTransit/botol_susu.glb`, supplied by the project owner (the "Milk Bottle" link in `../Credits.txt`, https://skfb.ly/QUGG, may belong to the older `baby_milk_bottle.glb` instead). **Confirm the licences and add the required attribution before publishing a build** (the CC0 statement above does not cover these).

## Fonts

Fredoka (Medium and Bold), Copyright 2016 The Fredoka Project Authors (https://github.com/hafontia/Fredoka-One), **SIL Open Font License 1.1**. Copied from the MathGate project; the licence text is in `assets/fonts/OFL.txt`.

## Original work

- Nursery props and wall decor in Bean's room: built in code from primitives (`scripts/house/nursery_kit.gd`), no third-party assets.
- Playgroup kits (ball pit, hedges, fence, gate, cubbies) and the big balls: built in code (`scripts/house/play_kit.gd`, `play_figures.gd`).
- Ride-on toy car `assets/models/toys/ride_on_car.glb`: modelled in Blender for this game (D-047).
- Audio: synthesized originals (`tools/generate_audio.py`), including Mochi's meow and hiss.
- Tools: Godot Engine 4.7 (MIT).
