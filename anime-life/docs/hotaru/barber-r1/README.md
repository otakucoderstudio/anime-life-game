# Anime Life - barber interior, r1

New barber interior (game key `barber`), built for the Godot 4.3 game with the same pipeline as the pharmacy r1 and bakery r1 interiors (numpy scripts that only write a GLB and a colliders JSON; PNG sheets by a small software rasteriser). Nothing here was tested in Godot.

## Numbers (also in numbers.json)

| | |
|---|---|
| hx | 7.70 (inner floor x -7.70..7.70, 15.40 wide) |
| hz | 6.40 (inner floor z -6.40..6.40, 12.80 deep) |
| door_x | 1.50, opening 2.74 x 2.8 = x 0.13..2.87 on the -Z wall (static open doorway with frame trim, no door leaf) |
| spawn | (1.5, 0.1, -5.7) facing +Z; 1.2 m radius and the full door lane are free |
| ceiling | 3.4 m top of bounds exactly, no ceiling plane (beams and fan rods touch 3.4) |
| walls | 0.20 thick, inner face exactly on the rect; outer bounds x +-7.90, z +-6.60, y -0.12 (floor slab) .. 3.4 |
| colliders extent | 15.80 x 13.20 (= GLB footprint, same convention as pharmacy, bakery, cafe, konbini) |
| budget | 17754 tris, 1 draw (1 node, 1 mesh, 1 material, 1 primitive) |

The inner size is what the GLB has, taken from the estimate (16.0 x 13.4 outer minus 0.30 per wall, rounded to 15.4 x 12.8). Not measured against the exterior GLB, which was not supplied.

## Contents

- `interior_barber_v1.glb`: node and mesh `interior_barber_v1`, material `interior_barber_v1_vcol` (vertex colours, flat normals, no textures, material block copied from the pharmacy file)
- `colliders_barber.json`: `{"barber": {extent_x, extent_z, boxes: [{id, center, size}]}}`, 47 furniture boxes `barber_01..47`, no wall boxes, no levels (single level)
- `numbers.json`, `CHANGELOG.md`, `verify_report.md` (+ `verify.json`)
- `sheets/`: 1 overview, 2 from the door, 3 close-ups, 4 top view with colliders, 5 wireframe
- `src/`: `build.py` (mesh + colliders from one set of numbers), `glb.py`, `verify.py`, `sheets.py`, `rast.py`, `template.json`. Run `python build.py OUT.glb OUT_colliders.json`, then `python verify.py GLB COLLIDERS verify_report.md verify.json numbers.json`.

## Layout

Door on -Z, 6 stations along the back wall (+Z) and 3 along the left wall, each a navy counter with marble top, mirror with bulbs, leather barber chair, pendant lamp, tools. Right wall: 3 shampoo basins with wash chairs, a shoe-shine chair, drinks fridge. Front: waiting area (two sofas, rug, coffee table, tv, magazine rack) left of the door, reception desk and product shelving right of the door. Middle: lounge (two armchairs, table, lamp), two shave chairs with steamer and tool trolley, a product gondola, barber pole by the door, plants, ceiling fans, beams, fairy lights. Black and cream checker floor.

Suggested light: one omni light, game side, about (0, 3.0, 0). Not part of the GLB.

## Honest rating (my own)

7 out of 10. Layout, clearances and colliders are verified by numbers and viewed in the renders. Held back by: no Godot test, a 15.4 x 12.8 room that is large for 17.8k tris so surfaces are plain, baked-colour lighting only, opaque mirrors, and no signage text. Colliders are boxes, so chairs and sofas collide as full blocks.
