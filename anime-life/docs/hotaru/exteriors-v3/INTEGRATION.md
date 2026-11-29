# Anime Life exteriors v3 (self-made, procedural)
All 15 numbered exteriors plus the school. One GLB = one mesh = one material (vertex colour, `prop.gdshader`: `COLOR.a<0.25` solid, `0.25-0.75` accent that glows at night). Y-up, metres, origin at centre-base of the building body. The front faces file -Z at yaw 0. Every building has its own door GLB(s) and an LOD1 GLB.
## Placement
Node at `(origin_x, 0, origin_z)` with `rotation.y = yaw` degrees (Godot, +90 turns the front from -Z to -X). Positive-x lots use yaw 90 (front toward the street at x=+9.9), negative-x Main Street lots use yaw -90, the school uses yaw 180. The same numbers are in `map_v4_table.json` and `map_v4_lots.csv`. Main Street frontage is |x| = 9.9. Door trigger x is +-9.72 for all street-front doors. Sign text is blank until names are picked.
## Door mounting
Door GLBs are children of the building node. Local mount z = **-(half_depth + 0.12)** (file coords, outside the recess), y = 0, x as listed. Hinged leaves have the origin on the hinge edge: rotate about Y to open (about 90 deg outward). Sliding leaves have the origin at the leaf centre-base: translate along X. Door heights are 2.0-2.6 m, a bit above V2.0's 2.1 m.
| Building | Lot | origin x | origin z | yaw | half depth | tris | LOD1 tris | Door mount |
|---|---|---|---|---|---|---|---|---|
| `ext_cafe_v3.glb` | 1 | 14.15 | -14.0 | 90 | 2.95 | 8754 | 120 | hinged `door_hinged` at x -0.49 |
| `ext_konbini_v3.glb` | 2 | -14.10 | -18.0 | -90 | 2.8 | 3776 | 48 | sliding `door_slide_L` at x -0.43, `door_slide_R` at x +0.43, each slides +-X by 0.85 (L left, R right) |
| `ext_ramen_v3.glb` | 3 | 13.05 | -26.0 | 90 | 1.95 | 3740 | 48 | sliding `door_slide` at x 0 (leaf is pre-offset in the file), slides along X by 0.9 |
| `ext_bakery_v3.glb` | 4 | -13.30 | -31.0 | -90 | 2.3 | 5412 | 48 | hinged `door_hinged` at x -0.52 |
| `ext_supermarket_v3.glb` | 5 | 15.60 | -40.0 | 90 | 3.8 | 4964 | 48 | sliding `door_slide_L` at x -0.58, `door_slide_R` at x +0.58, slide +-X by 1.1 |
| `ext_library_v3.glb` | 6 | -16.05 | -46.0 | -90 | 3.3 | 10516 | 60 | hinged double: `door_hinged_L` at x -0.92 (extends +x), `door_hinged_R` at x +0.92 (extends -x) |
| `ext_pharmacy_v3.glb` | 7 | 13.5 | -53.0 | 90 | 2.2 | 3848 | 36 | sliding `door_slide_L` at x -0.41, `door_slide_R` at x +0.41, slide +-X by 0.8 |
| `ext_boutique_v3.glb` | 8 | -13.4 | -70.0 | -90 | 2.2 | 3436 | 36 | hinged `door_hinged` at x +1.3 (door is right of centre at x 1.9) |
| `ext_station_v3.glb` | 9 | 16.4 | -80.0 | 90 | 4.0 | 3472 | 48 | sliding `door_slide_L` at x -0.59, `door_slide_R` at x +0.59, slide +-X by 1.1 |
| `ext_home_v3.glb` | 10 | 16.75 | -64.0 | 90 | 3.2 | 3672 | 48 | hinged `door_hinged` at x -0.5 |
| `ext_apartment_b_v3.glb` | 11 | -25.0 | -56.0 | 90 | 4.0 | 5950 | 72 | hinged double: `door_hinged_L` at x -0.85 (extends +x), `door_hinged_R` at x +0.85 (extends -x) |
| `ext_house_a_v3.glb` | 12 | -25.3 | -68.0 | 90 | 2.3 | 3032 | 48 | hinged `door_hinged` at x -0.5 |
| `ext_house_b_v3.glb` | 13 | -25.6 | -80.0 | 90 | 2.5 | 2804 | 48 | hinged `door_hinged` at x -0.5 |
| `ext_apartment_a_v3.glb` | 14 | -14.0 | -58.0 | -90 | 2.5 | 4666 | 60 | hinged double: `door_hinged_L` at x -0.85, `door_hinged_R` at x +0.85 |
| `ext_school_v3.glb` | SCHOOL | 36.2 | -117.7 | 180 | 4.5 | 6404 | 84 | hinged double: `door_hinged_L` at x -4.5 (extends +x), `door_hinged_R` at x -1.5 (extends -x). Tower and entrance are at local x -3 |

Total 74446 tris for all 15 at full detail. Each is one draw call. LOD1 is a box shell with window and awning blocks (36-120 tris), 1 draw call. Switch to LOD1 beyond about 60 m.

## Known limits
- Window glass is solid colour (true transparency needs a second material).
- Rear stoops and bins overhang a few lots by up to 0.6 m (apartment_a). Only ground clutter.
- Several buildings had two build/render passes, not three. Sheets from the in-engine renderer are in the zip.
- The library is the heaviest at 10,516 tris. Everything else is under 9,000.
- Lot 11 apartment_b and houses 12 and 13 face west, as in the current game.
