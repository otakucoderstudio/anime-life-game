# Traffic layout v1 (suggestion, from map v4 roads)
Frame: Godot meters, north = -Z, east = +X. Road asphalt 13 m, centre lines from map_v4_roads.csv.
Cross-section from the road centre: 0.3 m median line, driving lane 3.7 m (lane centre at 2.15 m), parking lane 2.5 m (centre at 5.25 m), then the 5.4 m sidewalk as in v4.
Traffic is LEFT-hand (Tokyo). If Akari already runs right-hand, swap the sign of the lane offsets, nothing else changes.
- N-S roads (x = c): northbound lane x = c - 2.15, southbound x = c + 2.15.
- E-W roads (z = c): eastbound lane z = c - 2.15, westbound z = c + 2.15.
- Vehicle facing: vehicle models face -Z at yaw 0, same as buildings (CORRECTED, v1 notes said +Z). Yaw 0 = heading north (-Z), 180 = south, +90 = west, -90 = east.
- Files: lanes_v1.json (lane centrelines per road + roundabout), parking_slots_v2.csv (174 parallel slots, pitch 5.8 m, with yaw), vehicles_tris_v1.csv, traffic_plan_v1.png (yellow = lanes, blue dots = slots).
- Slots skip: 10.5 m around each crossing, 22 m around the roundabout, 3.2 m around alleys on Main St, and the 3.5 m around each shop door (Main St).
- Roundabout (v5 concept, not in v4): centre (0, -100), ring lane radius 9.5 m, clockwise seen from above, yield on entry.
- Widest vehicle: bus 2.83 m, fits the 3.7 m lane; bus length 11 m needs 12 m turning room at the 13 m junctions, keep buses on Main St and Avenues 1-2.
- Budget tip: hero models are 3.3k-7.0k tris. 10 cars at hero would cost about 55k, at LOD1 about 11k. Suggest hero only within ~15 m of the player (max 2-3), LOD1 to ~50 m, LOD2 beyond. Whole 11-vehicle fleet: hero 61,100 tris total, LOD1 11,628 (road vehicles only).
Not tested in a live scene.
