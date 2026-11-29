# Military base kit v1 (7 models)
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid, 0.5 lit/glow).
- Y-up, meters, origin center-base. Entrances face file -Z (toward the zone gate on the map's north side).
- Lot mapping (map v6): mil_barracks_a/b/c -> MIL1/MIL2/MIL3 (22x18), mil_hq -> MIL4 (36x22), mil_depot -> MIL5 (32x34), mil_watchtower -> the 4 corner circles (r2.6, rotate freely), mil_gate -> the 6 m gate opening at x -176..-170, z 112.
- Each building ships with a thin ground apron slab sized to its lot (delete if the terrain already covers it).
- Tris: barracks_a 1,866 / barracks_b 1,074 / barracks_c 2,394 / hq 2,864 / depot 1,060 / watchtower 496 / gate 228.
- Bounding boxes: all fit their lots; barracks_c's external stair overhangs the 22 m width by about 0.15 m on the +x side. hq height 16.6 m includes the roof mast.
- Rendered in Blender only, not tested in Godot.
