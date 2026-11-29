# Interior colliders (konbini, cafe, library, metro, bedroom v2)
Files: colliders.json, interior_colliders.gd (paste-ready const), cat_bedroom_v2.json.
Frame: Godot meters, origin = floor centre of the room GLB, Y up, front (door) wall is -Z. Box = center + size (full extents).
Counters, shelves, coolers, tables, benches, desks, pillars, kiosks and machines are included as one box per piece (touching pieces merged when it wastes under 25 % extra area). Walls are not included; use the room bounds from each INTEGRATION.md.
Metro: metro_pit is a keep-out strip for the track pit (1 m drop) at z +3.0..+6.0.
Method: boxes were read from the actual geometry of each room as built, then merged. Pieces below 0.4 m (low tables, rugs, mats) and wall decor are left out on purpose. Check in game that the walking paths between shelves stay about 0.8 m wide.
Not verified in a running scene yet.
