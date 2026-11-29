# Apartment unit interior v1
One generic one-room flat, meant for apartment A and apartment B (both exterior doors load this unit). Inner 6.4 x 5.2 x 2.8 m (file x +-3.2, z +-2.6), origin floor centre, entrance wall at file -Z, door opening 1.1 m at x=0, open top. 1 GLB, 1 mesh, 1 material, 2,676 tris, 1 draw call (probed).
Contents: kitchenette (counter, hob, sink, wall cabinets, fridge), round dining table with 2 chairs, bed with nightstand, wardrobe, sofa and coffee table, TV unit, desk with chair, closed bathroom pod (box, not enterable), rugs, plant, ceiling lamps, two windows.
Spawn (0,0,-1.4) facing +Z. Exit trigger box 1.4 x 1.0 x 2.2 at (0,1.1,-2.0).
colliders_apartment.json: 20 hand-written boxes (Godot coords, z=-y). Door lane to the middle is 1.3 m wide (bathroom pod to TV unit). Tightest gaps: 0.35 m TV unit to desk (dead end), 0.4 m dining chair to coffee table.
Not included: apartment lobby, stairs and corridors, and the apartment exteriors are 6.8x13.2 (A) and 10.3x11.3 (B), so this unit covers only part of that volume. If you want the player to climb floors, tell us and we build a lobby plus corridor.
Limits: one pass plus renders, not walked in a live scene, bathroom is a solid box, door 2.2 m (V2.0: 2.1 m).
