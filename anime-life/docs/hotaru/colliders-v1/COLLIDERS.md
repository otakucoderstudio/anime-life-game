# Interior colliders (konbini, cafe, library, metro, bedroom v2)
Files: colliders.json, interior_colliders.gd (paste-ready const), cat_bedroom_v2.json.
Frame: Godot meters, origin = floor centre of the room GLB, Y up, front (door) wall is -Z. Box = center + size (full extents).
Counters, shelves, coolers, tables, benches, desks, pillars, kiosks and machines are included as one box per piece (touching pieces merged when it wastes under 25 % extra area). Walls are not included; use the room bounds from each INTEGRATION.md.
Metro: metro_pit is a keep-out strip for the track pit (1 m drop) at z +3.0..+6.0.
Method: boxes were read from the actual geometry of each room as built, then merged. Pieces below 0.4 m (low tables, rugs, mats) and wall decor are left out on purpose. Check in game that the walking paths between shelves stay about 0.8 m wide.
Not verified in a running scene yet.

## v1.1
- konbini_16 (1.8 x 0.94 x 0.7 at 1.7,-2.7) was a bad merge of the entrance items and covered the door at x 1.0 and the game spawn (1.0, -2.8). Replaced by konbini_16a (umbrella stand) and konbini_16b (two bins), both at z -3.2. The mat is floor only and has no collider. The door and spawn stay as they are.
- Not run in a scene yet.
