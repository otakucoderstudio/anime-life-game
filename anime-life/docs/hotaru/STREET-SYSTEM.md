# Anime Life: street system and lot guide
For anyone adding places, doors and interiors. Source: `godot-3d/main.gd` on release/apk-m5 (checked at c16028a / m26) and the master city map v3 (58 lots, 0 overlaps).

## 1. Coordinates
- Godot units, 1 unit = 1 m, Y up. **North is -Z** (up on the map), east is +X.
- Player spawn is (0, 0, 0) and walks toward -Z down Main Street.
- Every road is a 13 m wide asphalt slab (road 13 m, sidewalks beside it). Road centre lines below.

## 2. Streets and axes
| Name | Axis | Centre line | Extent | Notes |
|---|---|---|---|---|
| Main Street | N-S | x = 0 | z +6 to -112 | Shops on both sides, spawn at the north end |
| Side street W | N-S | x = -70 | z +6 to -112 | Generated blocks on both sides |
| Side street E | N-S | x = +70 | z +6 to -112 | Generated blocks on both sides |
| Avenue 1 | E-W | z = -38.75 | x -112 to 112 | Gap at the shop block: it stops at x = -22 and x = +22 (curb caps), the bakery/supermarket/library block stands there |
| Avenue 2 | E-W | z = -100 | x -112 to 112 | Traffic lights at the Main Street crossing |
| West Lane | N-S | x = -40 | z -1.5 to -93.5 | Runs into the North Connector (north) and Avenue 2 (south) |
| Sakura Lane | N-S | x = +40 | z -20 to -93.5 | South of the park, joins Avenue 2 |
| North Connector | E-W | z = -2 | x -48.5 to -8.5 | West half only, its sidewalks stop at West Lane |

Traffic lights: at x = +/-6.6, z = (-38.75 or -100) +/- 6.9.
Park + fountain: x 9 to 60, z -19 to -2, fountain at (34.5, -10.5).
School: centre (36.2, -118), yaw 180, front on Avenue 2.
Tokyo Tower: (4, 0, -235), code-built landmark, far south of the map edge.

## 3. Lots: how they are placed and numbered
Every building registers one rectangle with `occ_put(x0, x1, z0, z1)` (world coordinates). The occupancy list is the single source of truth: **58 lots, 0 overlaps** at v3. `occ_audit()` prints `OVL` lines for any overlap and `OCC lots=N overlaps=M` at the end.

**Numbered plots 1-14** (hand-placed Main Street layout, the `LAYOUT` const, models in `models/layout/`). Order = number:

| # | Name | Origin x,z | Yaw | Door |
|---|---|---|---|---|
| 1 | shop_cafe | 14.0, -14 | 90 | z -14, east side |
| 2 | shop_konbini | -13.4, -18 | -90 | z -18, west side |
| 3 | shop_ramen | 12.2, -26 | 90 | none yet |
| 4 | shop_bakery | -12.6, -31 | -90 | none yet |
| 5 | shop_supermarket | 14.9, -40 | 90 | z -40 ("store") |
| 6 | shop_library | -14.9, -46 | -90 | z -46 |
| 7 | shop_pharmacy | 12.6, -53 | 90 | none yet |
| 8 | shop_boutique | -12.7, -70 | -90 | z -70 |
| 9 | station_exterior | 16.0, -83 | 90 | metro trigger (7.4, -80) |
| 10 | home_exterior | 15.3, -64 | 90 | z -64 |
| 11 | apartment_b | -25.0, -56 | 90 | none |
| 12 | house_a | -25.0, -68 | 90 | none |
| 13 | house_b | -25.0, -80 | 90 | none |
| 14 | apartment_a | -12.4, -58 | -90 | none |

**L1, L2**: the two Sakura Lane houses, x 20 to 30, at z -58 and -69 (west side of Sakura Lane, yaw 90).
**School**: footprint x 22 to 50.4, z -123.7 to -109.2.
**G-blocks (G1...)**: the generated outer-city lots. `world_row()` builds one block on each side of every outer street (x = -70 and x = +70, z = -38.75 and -100) every 9.5 m, 13.5 m off the centre line, heights 11 to 23 m. G numbers are just the order in which the generated rectangles appear in the occupancy list, so they can shift when a lot is added or cleared. **Do not rely on a G number as a stable ID; use its x/z rectangle.** The map sheet lists each rectangle.

**Reserved zones** (`reserved` array, not solid, generated blocks must not be built there):
- Park: x 9 to 61, z -20 to -1
- North Connector area: x -48.5 to -8.5, z -10.5 to 6.5
- West Lane strip: x -47 to -33, z -92 to -1
- Sakura Lane strip: x 33 to 47, z -92 to -19
- Four cleared master-map blocks G6, G20, G21, G37 (x -54.8..-47 / 85.2..93 / 48.6..54.8 / 94.7..103.3, z about -19.6..-10.4, -28.5..-20.5, -23.5..-17.4)

## 4. Naming and conventions
- Models: `shop_*`, `station_*`, `home_*`, `apartment_*`, `house_*` (layout), `school_building` (kbld), `house_villa/cottage/bungalow/minka/duplex` (lane houses).
- Interiors: `interior_<kind>.glb` in `models/interiors/`. Kinds: cafe, konbini, library, metro_station (kind `metro`), bedroom/home ground floor.
- Interior origins: each room is built at `Vector3(300 + idx*40, 0, 0)` (`room_org`), far from the street.
- Asset rule: one GLB = one mesh = one material, vertex colours, Y-up, origin centre-base.

## 5. Yaw / front-facing rule
- **A layout model's front faces -Z at yaw 0.** Yaw +90 faces -X, yaw -90 faces +X, yaw 180 faces +Z.
- East side of Main Street (x > 0): yaw **90** (front faces west toward the street). West side (x < 0): yaw **-90**.
- Door trigger on east side is at x = +8.3, west side at x = -8.3.
- Exception: the older generated-house models (`house_for`, `world_row`) face +Z, so `ry` turns them to the street; check the model before reusing.
- Blender export: Blender +Y front exports to file -Z (file z = -Blender y).
- School at yaw 180 faces +Z toward Avenue 2 (it sits south of the avenue).

## 6. Doors and interiors
A door is an entry in `doors`: `{"p": Vector3(x, 0, z), "kind": "<kind>", "side": +1/-1, "ret": Vector3 (optional)}`.
- Trigger radius: the player must be within **1.0 m** of `p`.
- Shop doors use `p = (side*8.3, 0, door_z)`; `side` = +1 for east, -1 for west. Default street return point is `(side*6.2, 0, z)` unless `ret` is given.
- Examples: school `p (36.2, 0, -110.4)`, `kind "class"`, `side 1`, `ret (36.2, 0, -108)`; metro `p (7.4, 0, -80)`, `ret (5.6, 0, -80)`.
- Add a glow marker: `glow_box(size, colour, pos, intensity)` at the door.
- Interior definition (`NEWINT`): `g` glb name, `hx/hz` inner half-size, `dx` door x on the -Z wall, `sp` spawn, `ex` exit trigger z. Interior door is always on the -Z wall.
- Lighting for new interiors (m26): ambient 0.8, sun 0.5, omni 0.75 at +3.4 m, range hx*1.7.
- Colliders ship separately (`*-colliders-v1.zip`).

## 7. How to add a new place
1. Pick a lot. Prefer a **free numbered lot or an existing generated block** (fixing existing places comes before adding new ones). Check the target rectangle against the occupancy list and the `reserved` zones.
2. Place the model with the right yaw (section 5) and call `occ_put(x0, x1, z0, z1)` with its real footprint (use the AABB, as `layout_main()` does).
3. Keep **0 overlaps**: run a headless boot and confirm `OCC lots=N overlaps=0`:
   `godot --headless --path godot-3d --quit-after 90 --audio-driver Dummy`
4. Add the door entry (section 6) and, if it has an interior, a `NEWINT` row and the GLB.
5. Check the walkable path: sidewalk reaches the door, nothing blocks the trigger.
6. **Bump the master map version** (v3 -> v4 ...) and ship it with the change. Each new place means a new map version.
