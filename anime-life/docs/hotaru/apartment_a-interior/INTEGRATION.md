# Apartment unit interior v1.1 (fixes Akari's walk-test defects)
Replaces interior_apartment_v1.glb. Same room (inner 6.4 x 5.2 x 2.8 m, origin floor centre, entrance wall at file -Z, door 1.1 m at x=0). 1 GLB, 1 mesh, 1 material, 2,676 tris, 1 draw call (probed).
Changes:
1) TV unit moved off the entrance lane to the entrance wall left of the door (file x -1.4..-0.6, z -2.53..-2.08). Door x stays 0, spawn (0,0,-1.4) facing +Z is now free. No door_x offset needed (you can remove -0.95).
2) Coffee table shrunk to 0.5 x 0.9 and moved to x -1.75; dining set moved to (-0.3, z +0.5). Gap dining chair to coffee table is now 1.0 m (was 0.4 m).
colliders_apartment.json: still 20 boxes (Godot coords, z=-y), 5 changed: dining_table, dining_chair_a, dining_chair_b, coffee_table, tv_unit.
Check: a 0.6 m-wide capsule from the spawn reaches 99.6% of free floor in my 5 cm grid test (not tested in a live scene).
Remaining tight spots (dead-end pockets only): 0.2 m TV unit to bathroom pod, 0.57 m dining chair to kitchen counter, 0.25 m coffee table to sofa. Aisle through the middle is at least 0.7 m (dining table to coffee table), most >1.0 m.
Limits: door 2.2 m (V2.0: 2.1 m), bathroom is a solid box, no lobby yet.
