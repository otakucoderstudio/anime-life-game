# Prison kit v1 (6 models)
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid, 0.5 lit/glow).
- Y-up, meters, origin center-base. Entrances face file -Z (toward the gate on the map's low-z side).
- Lot mapping (map v6): pri_cellblock_a -> PRI1 (25x20), pri_cellblock_b -> PRI2 (26x20), pri_wing -> PRI3 (12x34), pri_workshop -> PRI4 (25x9), pri_watchtower -> the 4 corner circles (r2.8), pri_gate -> the gate at z~177.
- Each building ships with a thin ground apron slab sized to its lot (delete if terrain covers it).
- Tris: cellblock_a 3,736 / cellblock_b 5,260 / wing 2,440 / workshop 1,056 / watchtower 272 / gate 264.
- Cell windows are small with bars by design; lit windows use the accent alpha and glow at night.
- Rendered in Blender only, not tested in Godot.
