# Perimeter wall/fence kit v1 (military + prison zones) - Fathi request 01:48
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid, 0.5 lit). COLOR_0 exported as VEC4.
- Y-up, meters, origin center-base. Straight modules run along file X, tile on a 4 m grid; rotate 90 deg for the side edges.
- Military zone (x -220..-130, z 112..200, h=3.2 m): wall_mil_straight (72 tris), wall_mil_corner (120), wall_mil_gate (192), wall_mil_tower r2.6 (308).
  North edge (z=112, 90 m): gate opening x -176..-170 -> place wall_mil_gate centered at x=-173, fill both sides with straights. Corners get wall_mil_corner; 4 corner towers optional at the 4 zone corners.
- Prison zone (x -95..-5, z 182..226, h=4.5 m + anti-climb arms/rails): wall_pri_straight (232 tris), wall_pri_corner (280), wall_pri_gate (192), wall_pri_tower r2.8 (308).
  Gate sits on the south edge (z=182).
- Gates are 8 m wide overall with a 6 m clear opening; the rust sliding leaf is parked open against the +X pylon. Delete or animate the leaf as you like.
- Corners: the L corner piece has its post at the origin corner with arms running -X and -Y; rotate to the four orientations.
- tris.json has per-model counts. Whole-zone perimeter is ~50 modules, well under 15k tris either zone.
- Rendered in Blender only, not tested in Godot.
