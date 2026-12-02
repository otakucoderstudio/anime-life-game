# beach_cafe_pavilion (SEA1) - stage 2: interior
Ordered by Akari. Game files only. NOT Godot-tested (our own software renders).
- glb/beach_cafe_pavilion.glb: opaque vertex-colour material + `glass` node (alpha 0.4) + `string_lights` node with material EM_string_lights (alpha 0.5, emissiveFactor [1.0, 0.85, 0.5]). Fallback: glb/beach_cafe_pavilion_opaque_lowq.glb (ONE material, no emissive).
- Door: door_L/door_R, doors_open 25 keys, 1.0 s, LINEAR, 0.8 m slide each (1.6 m).
- Interior: finished ceiling with 2 beams and 3 pendants, wood floor, L-shaped counter (staff zone front-right, staff gap x 6.0..6.8), pastry display, coffee machine, till, 3 counter stools, back bar, espresso setup, fridge, menu board, 2 four-top tables + 1 two-top (8 chairs at the two four-tops + 2 at the two-top + 3 counter stools = 13 seats, 10 without the stools), kitchen behind a partition (gap x -0.7..0.3 at z 1.5): sink, stove with hood, prep island, shelving, fridge, bin, back service door.
- String lights: bulbs are now crossed quads (4 tris each), was 12-tri boxes: 876 -> 292 tris. Emissive material added.
- Tris 3,536 (target 4,000, ceiling 5,500).
- Colliders (17 furniture, 3 interior boxes): same layout as the hotel (confirmed). furniture centre [x,y,z] x,z building-centre, y up from the floor, level 0. No colliders for chairs, stools, counter-top items, lamps, foliage.
- Not Godot-tested: import, collisions, emissive look at night, door animation, glass sorting.
- Doc note from Hotaru: margins 7.0 m west / 7.2 m east, sand strip 4.2 m (README stage 1 said 8 m / 5 m).

## v1.0.1
- Colliders: the duplicate counter-L box in interior_walls is removed (interior_walls now has 2 boxes: the kitchen partition pieces). The counter leg stays as the furniture box at (1.2, 0.5, -2.35), 0.55 wide.
- placement_sea1.csv note corrected to 7.0 m west / 7.2 m east margins and 4.2 m sand strip.
- GLBs are byte-identical to stage 2. Not Godot-tested.
