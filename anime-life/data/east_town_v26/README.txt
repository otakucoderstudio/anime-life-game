EAST TOWN COLLIDERS v2.6 - walk rows end at the landing front face
Generated 2026-12-07 by Marwan's Instinct from the v2.5 set. Software only, NOT Blender, NOT Godot-tested.

WHAT CHANGED FROM v2.5
Four walk rows, and nothing else. A ramp row used to end at the landing block outer edge. Past the landing front
face the surface is underneath the landing block and 0.221 m below the floor it lands on, so a capsule walking up
stops short: her cast read the floor at 3.380 until z -6.07 and then 3.200 at -6.48, 0.579 at -7.02. Each row now
ends at the landing front face, where the floor begins.

THE ARITHMETIC
External runs (all three houses). Landing block measured in the corrected mesh: x 1.8802..2.7961,
y 3.1720..3.3800, z -6.0563..-5.7430. The stair climbs toward -z, so the front face is z -5.7430.
   bottom (2.36225, 0.260, -1.6304)   top (2.36225, 3.380, -5.7430)
   dz   = -1.6304 - (-5.7430) = 4.1126 m      (was 4.4259 m to the outer edge -6.0563)
   rise =  3.380 - 0.260      = 3.1200 m
   slope = atan(3.1200 / 4.1126) = 37.186 deg  (was 35.182)
   length = sqrt(4.1126^2 + 3.1200^2) = 5.1622 m
tall_rust's internal run (et_house_5_int_walk1). Landing block measured in the same mesh:
x 1.9284..2.7961, y 6.1800..6.3800, z -1.6499..-1.3366. Front face z -1.3366.
   bottom (2.36225, 3.380, 2.7760)    top (2.36225, 6.380, -1.3366)
   dz   =  2.7760 - (-1.3366) = 4.1126 m      (was 4.4259 m to the outer edge -1.6499)
   rise =  6.380 - 3.380      = 3.0000 m
   slope = atan(3.0000 / 4.1126) = 36.109 deg  (was 34.131)
   length = sqrt(4.1126^2 + 3.0000^2) = 5.0905 m
The two runs share a footprint length because both landing blocks are 0.3133 m deep; the internal run rises 0.120 m
less, so its slope is the shallower of the two.

WHAT DID NOT CHANGE
All 149 boxes byte-identical in id, centre, size and level. Geometry hash of (id, centre, size) matches v2.1 in all
eight files. levels_slab_top_y unchanged in all eight. stairs_runs unchanged in all eight. Walk row centre x,
width 0.8677, level, steps 15 and axis are unchanged; only top z, slope_deg and the new dz / rise / run_length /
landing_front_face_z fields differ, plus the prior z kept as top_edge_prior_v25.

WALK ROWS
  {"id": "et_house_1_int_walk0", "kind": "ramp", "walkable": true, "level": 0, "run": 0, "bottom": [2.36225, 0.26, -1.6304], "top": [2.36225, 3.38, -5.743], "width": 0.8677, "slope_deg": 37.186, "steps": 15, "axis": "z", "slope_basis": "footprint to landing front face", "derived_from": "mesh", "dz": 4.1126, "rise": 3.12, "run_length": 5.1622, "landing_front_face_z": -5.743, "top_edge_prior_v25": -6.0563}
  {"id": "et_house_2_int_walk0", "kind": "ramp", "walkable": true, "level": 0, "run": 0, "bottom": [2.36225, 0.26, -1.6304], "top": [2.36225, 3.38, -5.743], "width": 0.8677, "slope_deg": 37.186, "steps": 15, "axis": "z", "slope_basis": "footprint to landing front face", "derived_from": "mesh", "dz": 4.1126, "rise": 3.12, "run_length": 5.1622, "landing_front_face_z": -5.743, "top_edge_prior_v25": -6.0563}
  {"id": "et_house_5_int_walk0", "kind": "ramp", "walkable": true, "level": 0, "run": 0, "bottom": [2.36225, 0.26, -1.6304], "top": [2.36225, 3.38, -5.743], "width": 0.8677, "slope_deg": 37.186, "steps": 15, "axis": "z", "slope_basis": "footprint to landing front face", "derived_from": "mesh", "dz": 4.1126, "rise": 3.12, "run_length": 5.1622, "landing_front_face_z": -5.743, "top_edge_prior_v25": -6.0563}
  {"id": "et_house_5_int_walk1", "kind": "ramp", "walkable": true, "level": 1, "run": 1, "bottom": [2.36225, 3.38, 2.776], "top": [2.36225, 6.38, -1.3366], "width": 0.8677, "slope_deg": 36.109, "steps": 15, "axis": "z", "slope_basis": "footprint to landing front face", "derived_from": "mesh", "dz": 4.1126, "rise": 3.0, "run_length": 5.0905, "landing_front_face_z": -1.3366, "top_edge_prior_v25": -1.6499}

ROWS PER FILE
  et_house_1_int.json                boxes 30  walk 1
  et_house_1_sand_shed_v2.json       boxes  8  walk 0
  et_house_2_brick_dormer_v2.json    boxes  8  walk 0
  et_house_2_int.json                boxes 30  walk 1
  et_house_4_green_bungalow_v2.json  boxes 11  walk 0
  et_house_4_int.json                boxes 24  walk 0
  et_house_5_int.json                boxes 30  walk 2
  et_house_5_tall_rust_v2.json       boxes  8  walk 0
  TOTAL boxes 149  walk rows 4

HASHES - v2.5 then v2.6
  et_house_1_int.json                v2.5 cc5f5ae78557a974866b27361e62cec0c5d7ead8052b59f9fb03a86ea232ea31
                                     v2.6 8a558f97b021ce8c0ba00c2defdf9e458f94120760b93a602ae5e398bc3c939b
                                     geom MATCH  dedc45a330c70e0edae3e7983bcdd2351733b83b62deb4fbe9ed54e0708ff9bb
  et_house_1_sand_shed_v2.json       v2.5 451fb4e88391e7f752f15438e2ef37d2b3e70878401fd9b9d2ccb51254e19c85
                                     v2.6 ff8d5aa7a732c78940689d7997c38f0b36aead7a505a5b32bcee01938db4719e
                                     geom MATCH  e539c45023767608c81af5204d076d91ff7374d4eff2933675408028d4da59c0
  et_house_2_brick_dormer_v2.json    v2.5 81e5031f9236788970e5d09478e4775023d475c96cf76c3263963d527c857c37
                                     v2.6 017c31eb37264b119bd936f0200a23d6489a38d919b7df3966a2d0a3684c6284
                                     geom MATCH  f1bfd21187267eef57924449ad93532e83b89653b32407e6f7fa029fd20ee31a
  et_house_2_int.json                v2.5 8046801f06d81620d063e2f10c13dc56fd377713ac64b8e7ac7f5f2445883555
                                     v2.6 1a1cd0af1bf742d82357e226dd71ed6893ba1347e197a5e52bc1897915dd40c3
                                     geom MATCH  a66a49e232cc2f4a5a29d988656bf9532beeecec2b9068571cd7e95bdce9d927
  et_house_4_green_bungalow_v2.json  v2.5 0b8fceb3156b441e3e3c859ad4d8edaba7323bcdad90928fee79d40f05f56e11
                                     v2.6 812fc016c5a4f68ac662479d82d5367a4ee5de2df70da5a3111d6943d55db3a2
                                     geom MATCH  a8bd4d67c1c57b8b968e313e743efab198b190ecd3538bcb8dd7eb1b753a7083
  et_house_4_int.json                v2.5 d6cf46a974b1916b5f1f67cc9b0d09797f7820fdde85826b76f98d0cb0e7d207
                                     v2.6 813175444babec69fdb009b9deac7be33ef272a236985c5bc5feb61ce71c0e33
                                     geom MATCH  9a7750a8a22a3c2265555b3d34200a2347a04c0fa8e3adce967bedaa2d3bac63
  et_house_5_int.json                v2.5 a240c71881034d23761f9e361a55c7ba155921ac806153e46a7f6c1352b41f73
                                     v2.6 cb4174c1a1148493b1fb4467f1012d85d7d92466a45ab6bc19061a8f8312c3d2
                                     geom MATCH  9c6754ea0f0e88ca93e340295b0035a5ebc7674800c6ca09daaacab8dfee7913
  et_house_5_tall_rust_v2.json       v2.5 1621d65e6a9b3a06d5fa2ea12e944d04ca2c9d0f1998de523ce3542b6731fef5
                                     v2.6 a6ef9ff813da39456c8c40601abb87e032e0e57e9c6e50cd47caaa2ea3cf4c3e
                                     geom MATCH  41f989c4d06fc1d467aa55b1435d9618818c6c46c6ffde13693530c8aa1cf76d

MESH STATE
The three interior GLBs in anime-life-east-town-mesh-stair-v2.4.zip carry the corrected stair (15 risers at 0.2080,
landing block out to x 1.8802, posts raised). These walk rows describe that geometry.

FILES
  colliders/*.json   eight collider files, GLB-local metres, Y up, origin centre-base, front -Z
  checks.json        per-file hashes, row counts, per-row arithmetic
  README.txt         this file
