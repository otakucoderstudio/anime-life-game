# Pharmacy interior v1
Pairs with the pharmacy exterior (body 7.0 x 4.4 m, door x=0). Inner 6.6 x 4.0 x 3.2 m (file x +-3.3, z +-2.0), origin floor centre, entrance wall at file -Z, door opening 1.5 m at x=0, open top. 1 GLB, 1 mesh, 1 material, 6,380 tris, 1 draw call (probed).
Contents: green-topped counter with register and card reader, tall medicine cabinet behind it, wall shelving of boxes on the west and back walls, a free-standing gondola, window display sills, 2 waiting chairs, blood-pressure kiosk, leaflet rack, lit green-cross wall mark, hanging lamps, plant, mat. Sign text blank.
Spawn (0,0,-1.4) facing +Z. Exit trigger box 1.6 x 1.0 x 2.2 at (0,1.1,-1.8).
colliders_pharmacy.json: 18 hand-written boxes (Godot coords, z=-y). Door lane x -0.75..0.75 is free to the counter. Tightest gap 0.33 m between gondola and the west window sill (a dead end, the main route goes round the other side); main aisles >= 0.9 m.
Limits: one pass plus renders, not walked in a live scene, glass is solid colour, door 2.2 m (V2.0: 2.1 m).
