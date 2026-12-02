# Anime Life - clothing store interior, round r1

New interior for the clothing store (game key `clothing`), built from scratch with the same pipeline as the pharmacy and bakery r1 interiors (numpy builder, one node/mesh/material, vertex colours, flat normals). **Nothing here is tested in Godot.**

## Numbers (numbers.json, read from the GLB)

| | |
|---|---|
| hx / hz | 8.70 / 7.40 (inner floor 17.4 x 14.8, origin at floor centre, no z offset) |
| door_x | 1.8, opening 2.74 x 2.8 = x 0.43..3.17, on the -Z wall, static open doorway with frame |
| spawn | (1.8, 0.1, -6.7) = (door_x, 0.1, -hz+0.7), facing +Z |
| walls | 0.20 thick, inner faces exactly on the rect; outer bounds x +-8.90, z +-7.60 |
| height | y -0.12 (floor slab) to exactly 3.4, no ceiling plane (ceiling beams stop 1 cm under 3.4) |
| colliders extent | 17.8 x 15.2 (= GLB footprint, same convention as the earlier files) |
| budget | 18684 tris, 56052 verts, 1 draw (1 node, 1 mesh, 1 material, 1 primitive) |

Names: node/mesh `interior_clothing_v1`, material `interior_clothing_v1_vcol`. Collider key `clothing`, ids `clothing_01..26`, furniture only, y up, centre/size in room-centre coords, no per-box level (single level).

## Layout

Door on -Z. Entry mat and a rose runner rug along the central aisle (x 0.8..2.8) to the cashier counter at the back (z 5.45..6.15) with a hanger logo panel and a shelf unit behind it. Two front window platforms with 8 mannequins and window glass either side of the door. Wall bays on the left, right and back-left walls: hanging rails, folded stacks, shoe shelves, bags. Five round racks near the front, fold tables, three gondola racks, shoe bench and shoe tier, accessory spinner, floor mirror, two standing mannequins. Four fitting rooms with curtains and mirrors in the back-right corner. Ceiling beams, pendant lamps, clerestory strips.

Clear zone: the door lane (x 0.43..3.17) is free of colliders and mesh all the way to the counter front (z 5.41); the door zone (opening + 0.3 m each side, 1.2 m deep) is clear.

## Files

`interior_clothing_v1.glb`, `colliders_clothing.json`, `numbers.json` (= `dims.json`), `CHANGELOG.md`, `verify_report.md` (+ `verify.json`), `sheets/` (overview, from-door, close-ups, top view with colliders, wireframe), `src/` (`build.py`, `glb.py`, `verify.py`, `sheets.py`, `rast.py`, `template.json`, `decals.json`). Run: `cd src && python build.py template.json ../interior_clothing_v1.glb ../colliders_clothing.json ../numbers.json`, then `python verify.py ../interior_clothing_v1.glb ../colliders_clothing.json ../verify_report.md ../verify.json` and `python sheets.py ../interior_clothing_v1.glb ../colliders_clothing.json ../sheets`. Tooling only builds GLBs and PNGs.

## Honest notes

- Not tested in Godot. Numbers come from the GLB and my own verifier.
- Offsets: all free quads (decals, panes, mirrors, tags, signs) are checked >= 10 mm from any parallel surface; boxes are checked for same-facing coplanar overlap (< 1.5 mm). Furniture backs sit 4 cm off the wall. Garment bars and stacked boxes keep 3 mm or more between parallel faces (not 10 mm).
- Window glass and mirrors are flat pale emissive quads, no real glass or reflections. Baked colour shading only.
- Wall bay colliders are one box per continuous wall run (conservative, include hanging garments). Round racks use 1.36 m squares. The cabins are one solid box (not enterable).
- Garments are axis-aligned boxes, so it reads as stylised low poly. The tri count (18.7k) is at the top of the earlier range.
- One omni light per room is a game-side setting; a suggested position is in numbers.json.
- Honest rating (mine): 7 / 10.
