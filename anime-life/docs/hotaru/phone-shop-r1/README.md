# Anime Life - phone shop interior, r1

New interior for the phone shop (exterior `shop_phone_ext.glb`: outer 10.64 x 7.7 m, height 5.5). Round 1, built fresh with the same pipeline and standards as the accepted r1 interiors (cafe v32, konbini v3, ramen / bakery / pharmacy r1). The exterior has no old interior to resize, so there is no before/after sheet; sheet1 is a plain overview.

## Numbers (also in numbers.json)

| | |
|---|---|
| hx | 5.12 (inner floor x -5.12..5.12, 10.24 m) |
| hz | 3.65 (inner floor z -3.65..3.65, 7.30 m, origin at floor centre, no z offset) |
| door_x | 0.0 relative to the rect centre; opening 2.4 x 2.8 = x -1.20..1.20, on the -Z wall, static open doorway with frame and lintel (the animated sliding leaves live on the street exterior) |
| back door | 1.0 m decorative closed leaf at x -3.6 on the +Z wall; not an exit, no opening in the wall |
| ceiling | 3.4 m, no ceiling plane, nothing above 3.4 (beams and ties touch it) |
| walls | 0.20 thick, inner faces exactly on the rect; outer bounds x +-5.32, z +-3.85 (= the exterior 10.64 x 7.7 footprint) |
| colliders extent | 10.64 x 7.7 (= GLB footprint) |
| budget | 8549 tris, 1 draw (1 node, 1 mesh, 1 material, 1 primitive) |
| spawn | (0.0, 0.1, -2.95) facing +Z; ~1.2 m clear in front of the door |
| lights | one omni per room, position (0, 2.95, 0); emissive vertex colours on screens / LED strips / lamp shades |

## Contents

- `interior_phone_v1.glb`: node and mesh `interior_phone_v1`, material `interior_phone_v1_vcol` (vertex colours, flat normals, no textures, same material settings as the other interiors)
- `colliders_phone.json`: `{"phone": {extent_x, extent_z, boxes: [{id, center, size}]}}`, 22 furniture boxes `phone_01..22`, furniture only, no wall boxes
- `numbers.json`, `CHANGELOG.md`, `verify_report.md` (+ `verify.json`)
- `sheets/`: sheet1 overview, sheet2 from the door, sheet3 close-ups, sheet4 top view with colliders, sheet5 wireframe
- `src/`: fresh scripts (numpy, scipy, PIL): `build.py` (mesh + colliders from one set of numbers), `glb.py`, `verify.py`, `sheets.py`, `rast.py`. Run: `python build.py TEMPLATE_GLB OUT.glb OUT_colliders.json`; the template GLB is only read for the material block (any earlier interior GLB works, e.g. the bakery r1 file). Tooling builds GLBs and PNGs only.

## Layout

Door 2.4 m at x 0 on -Z, clear lane and door zone, teal runner from the mat to the back wall. Back wall (+Z): brand display wall (cupboard base, 4 lit shelves of phone boxes, glowing logo band), service counter with register, card terminal, repair mat, tools, lamp and monitor, two customer stools, and the decorative back door at x -3.6. Left wall: accessories bay (slatwall with carded hang items) plus three phone-box shelf bays. Right wall: experience bar with 4 demo tablets, 3 bar stools, promo posters. Two island display tables with 5 demo phones each plus a smartwatch stand and an accessory bin. Two round hero podiums flanking the front corners, trade-in kiosk, waiting bench with leaflets, 3 plants. Ceiling: 2 beams, 8 ties, 3 track rails with 15 spot heads, hanging brand sign over the lane and a repairs sign over the counter. Wall clock, hours board, sconces, entrance mat.

## Verification

`verify_report.md`: all 27 checks pass, measured on the delivered GLB and collider file (bounds, names, single draw, door opening empty, colliders inside the rect, walk-height geometry inside colliders, lane and door zone clear, 100% of the free floor reachable from the door at player radius 0.25, no ceiling plane). Renders inspected for floating objects, clipping, z-fight and mirrored text (no text used anywhere, only abstract bars).

## Honest rating (my own)

7 out of 10. Dimensions, clearance, collider fit and reachability are verified by numbers, the look matches the other interiors and the shop is fully furnished. Held back by: not tested in Godot, opaque "glass" and emissive-only lighting, the runner is a bold colour block that may want toning down to match street materials, and the back door is decoration only by request. Nothing here has been loaded in the engine.
