# Anime Life - electronics store interior, r1

New interior for the electronics shop (exterior `shop_electronics_exterior.glb`, outer 20.0 x 14.4). Same pipeline and deliverable layout as the bakery / pharmacy r1 packages. Not tested in Godot.

## Numbers (also in numbers.json / dims.json)

| | |
|---|---|
| hx | 9.7 (inner floor x -9.7..9.7) |
| hz | 6.9 (inner floor z -6.9..6.9), origin at floor centre, no z offset |
| door_x | 2.1 (centre of the opening), opening 2.74 x 2.8 = x 0.73..3.47, on the -Z wall |
| spawn | (2.1, 0.1, -6.2), facing +Z |
| ceiling | top of bounds exactly 3.4, no ceiling plane |
| walls | 0.20 thick, inner face exactly on the rect; outer bounds x +-9.9, z +-7.1, y -0.12..3.4 |
| colliders extent | 19.8 x 14.2 (= GLB footprint, same convention as the accepted files; inner is 19.4 x 13.8) |
| budget | 18000 tris, 54000 verts, 1 draw (1 node, 1 mesh, 1 material, 1 primitive) |

The inner size equals the brief estimate (19.4 x 13.8), so no exterior mismatch is expected, but the real exterior inner size was not measured here.

## Contents

- `interior_electronics_v1.glb`: node and mesh `interior_electronics_v1`, material `interior_electronics_v1_vcol` (vertex colours, flat normals, no textures, material block copied from the earlier interiors via `src/template.json`)
- `colliders_electronics.json`: `{"electronics": {extent_x, extent_z, boxes: [{id, center, size}]}}`, 40 furniture boxes `electronics_01..40`, room-centre coordinates, y up, no wall boxes, no levels
- `numbers.json`, `dims.json`, `CHANGELOG.md`, `verify_report.md` (+ `verify.json`)
- `sheets/`: sheet1 overview, sheet2 from the door, sheet3 close-ups, sheet4 top view with colliders, sheet5 wireframe
- `src/`: `build.py`, `glb.py`, `verify.py`, `sheets.py`, `rast.py`, `template.json` (numpy, scipy, PIL; only builds GLB / JSON / PNG). Run: `python build.py OUT.glb OUT_colliders.json`.

## Layout

Door on -Z, open doorway with frame, lintel and a 3 cm mat; two anti-theft pylons beside it (outside the door zone). A blue guide stripe runs from the door to a round promo pedestal 6 m inside; the lane x 0.73..3.47 is clear up to it, 1.2 m radius round the door is clear.
- Back wall (+Z): tech support bar with monitors and stools (back-left), two TV banks (3 TVs each on media cabinets with soundbars, consoles, speakers), a closed staff door in the centre, home theatre nook (big TV, sofa, rug, coffee table, speakers, lamp) back-right. TV tower (4 screens, two-sided) in front of the staff door.
- Left wall: seven accessory / phone bays (shelves and peg hang-packs). Front wall left: seven charger / cable bays.
- Centre-left: three laptop tables (8 laptops each), a phone and tablet table, a gaming desk with three monitors, a glass camera counter, a phone table, an audio gondola.
- Right: two-sided gondolas of small appliances (three rows), large appliance row on the right wall (fridges, washers), checkout island with two POS terminals and queue posts, shelves behind it, AC units, hanging category signs, ceiling light panels, ducts and spot tracks.

## Rules checked (verify_report.md)

Names, one node/mesh/material, bounds, top y 3.4, no ceiling plane, inner faces on the rect, door opening clear, colliders furniture only and 1 cm clear of walls (they sit 5.5 cm off), walk-height geometry inside colliders, lane and door zone clear, spawn free, all floor reachable (radius 0.25), no coplanar / sub-9.5 mm same-facing overlaps (z-fight check), decals and signs at >= 10 mm off their surface.

## Honest notes

- Nothing is tested in Godot. Sheets are from a small software rasteriser, not the engine (no real lighting, flat shading).
- 18k tris is at the top of the earlier range (bakery 12.9k); the room is about 7x the bakery floor.
- Signs use bars and blocks instead of text (no lettering, so nothing can be mirrored).
- Screens are opaque vertex colours, no glass transparency. Light panels and screens are plain colours, not real emission.
- Collider boxes are coarse: whole shelf runs, tables incl. items, TV banks at cabinet footprint.
- The omni light is not in the GLB: suggested position (0, 3.0, 0), see numbers.json.
