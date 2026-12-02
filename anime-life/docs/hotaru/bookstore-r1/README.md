# Anime Life - bookstore interior, r1

New interior for the bookstore shop (game key `bookstore`), same pipeline as the pharmacy/bakery r1 builds (numpy-only generator, GLB writer, verifier, software-rendered review sheets). Built for the exterior footprint 20.0 x 14.4 (z -6.39..8.0), est. inner 19.4 x 13.8. Nothing here is tested in Godot.

## Numbers (also in numbers.json)

| | |
|---|---|
| hx | 9.70 (inner floor x -9.70..9.70) |
| hz | 6.90 (inner floor z -6.90..6.90, origin at floor centre, no z offset) |
| door_x | 2.10, centre of the opening; opening 2.74 x 2.8 = x 0.73..3.47, on the -Z wall, open doorway with frame, lintel and a low threshold (static) |
| spawn | (2.1, 0.1, -6.2) facing +Z |
| ceiling | 3.4 m top, no ceiling plane, nothing above 3.4 (three beams touch it) |
| walls | 0.20 thick, inner face exactly on the rect; outer bounds x +-9.90, z +-7.10, y -0.12..3.40 (floor slab at -0.12 like the earlier ones) |
| colliders extent | 19.8 x 14.2 (= GLB footprint) |
| budget | 21407 tris, 64221 verts, 1 draw (1 node, 1 mesh, 1 material, 1 primitive) |

The tri count is above the small shops (12-18k) because the floor is about 268 m2 (10x the bakery) and the room is mostly books. Books are chunky stylised spines in groups, face-out covers on some shelves.

## Contents

- `interior_bookstore_v1.glb`: node and mesh `interior_bookstore_v1`, material `interior_bookstore_v1_vcol` (vertex colours, flat normals, no textures, same material settings as the earlier files)
- `colliders_bookstore.json`: `{"bookstore": {extent_x, extent_z, boxes: [{id, center, size}]}}`, 41 furniture boxes `bookstore_01..41`, room-centre coordinates, y up, no wall boxes, no levels
- `numbers.json`, `CHANGELOG.md`, `verify_report.md` (+ `verify.json`)
- `sheets/`: sheet1 overview, sheet2 from the door, sheet3 close-ups, sheet4 top view with colliders, sheet5 wireframe
- `src/`: `build.py` (mesh + colliders from one set of numbers), `glb.py`, `verify.py`, `sheets.py`, `rast.py`, `template.json` (material block only). Run: `python build.py template.json OUT.glb OUT_colliders.json`. Tooling only builds GLBs and PNGs.

## Layout

Door on -Z at x 2.1 with a 1.2 m+ clear zone (nearest furniture is 2.5 m away). Wall bookcases (5 shelf rows, 2.6 m) along the left, back and right walls and the front wall left of the door (4 rows), a rolling ladder with a brass rail on the back wall. Five free-standing double-sided 1.5 m cases in two blocks (left block x -7.2/-4.4/-1.6, right block x 5.5/7.6). Checkout counter with register, bags and a postcard spinner front-left, sale crates beside it. New-releases table and a round table with a stack display in the middle, book cart. Reading nook front-right (sofa, armchair, coffee table, rug, floor lamp, framed prints). Cafe back-right (counter, espresso machine, pastry case, menu board, cup shelves, two tables with chairs). Kids corner back-left (rug, teepee, beanbags, small table and stools, low picture-book case). Plants, a globe, pendant lamps, paper lanterns, three ceiling beams, fairy lights, bunting.

Spawn and door: the 1.2 m radius around the door and the straight lane from the door to the display table (z -2.05) have no collider and no mesh; the floor is 100% reachable from the spawn at player radius 0.25 (155.7 m2 free of 267.7 m2).

Views in the sheets are right-handed: looking toward +Z, +X is on the left of the picture. The model contains no text or lettering (signs, menu board and labels are colour bars), so nothing can be mirrored.

## Honest rating (my own)

7 out of 10. Layout, clearance, collider fit and wall clearances are verified by numbers; the renders look consistent and readable. Held back by: no Godot test, baked-colour lighting only (one omni light per room is up to the game), software-rendered sheets (no real shading), some narrow gaps between neighbouring colliders in the kids corner and cafe (all reachable), and the higher tri count.
