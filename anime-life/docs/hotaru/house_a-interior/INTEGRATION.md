# House A and House B ground-floor interiors v1
Both are ground floors only. The upper floor is NOT built: the stairs are a solid stair block (visual only, collider is a box, not walkable). Say if you want an upper floor.
Common: Y-up, origin floor centre, entrance wall at file -Z, door opening 1.1 m at x=0, open top, 1 GLB, 1 mesh, 1 material, 1 draw call (probed). Spawn (0,0,-(D/2-1.2)) facing +Z. Exit trigger 1.4 x 1.0 x 2.2 at (0,1.1,-(D/2-0.2)).
House A (exterior house_a 7.8 x 8.5): inner 7.6 x 7.0 x 2.8, 3,560 tris. Spawn (0,0,-2.3), exit (0,1.1,-3.3). Open living, dining for 4, kitchen along the back-left wall, WC box back-right (closed), stair block on the east wall, sofa + TV on the west side, shoe rack and genkan mat at the door. colliders_house_a.json: 21 boxes.
House B (exterior house_b 8.8 x 5.2): inner 4.8 x 8.4 x 2.8, 3,012 tris. Spawn (0,0,-3.0), exit (0,1.1,-4.0). Narrow plan: kitchen at the back, 2-seat table, TV and sofa in the middle, stair block on the east wall. colliders_house_b.json: 17 boxes.
Gaps: A tightest 0.65 m (coffee table to TV), main route 1.05 m at the door; B tightest 0.45 m (shelf to TV, bypassed by a 1.15 m route right of the sofa).
Orientation caveat: I assumed the door wall is the long side of exterior A (8.5 m) and the short side of B (5.2 m). If the exterior door is on the other axis, tell us.
Limits: one pass plus renders, not walked in a live scene, door 2.2 m (V2.0: 2.1 m).
