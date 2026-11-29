# Supermarket interior v1
Pairs with ext_supermarket_v3 (exterior body 9.2 x 7.6 m = room 8.8 x 7.2 plus 0.2 m walls). Room 8.8 x 7.2 x 3.4 m, origin floor centre, entrance wall at file -Z, entrance opening centred at x 0, 2.3 m wide (matches the sliding door GLBs, mount them at the exterior's door position). Open top like the other interiors. One GLB, one material, 19,352 tris, 1 draw call (probed). This is the heaviest interior, so it needs the interior-only scene.
Contents: back-wall dairy and frozen coolers (two 4 m runs), three gondolas with price rails, end signs and hanging aisle signs, two tall wall shelf runs on the left, produce wall racks and two produce tables on the right, two checkout lanes with belts, registers and lane signs, cart corral and basket stack at the entrance, mat, bin, plants, sale banner.
Clearances: aisles between gondolas 1.0 m, back coolers to first gondola 1.05 m, left shelves to gondola ends 0.85 m, produce table to produce wall 0.73 m (tightest), checkout lane gap 0.9 m.
Spawn: player enters at (0, 0, -3.0) in file coords (just inside the door) facing +Z.
colliders_supermarket.json: 16 boxes, Godot coordinates (centre, size, z = -y).
