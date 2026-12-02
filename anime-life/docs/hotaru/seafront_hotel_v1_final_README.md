# seafront_hotel (H6) v1 FINAL (stage 5): night emissive nodes added to the stage 4 build
Game files only. NOT Godot-tested (our own software renders).

## Stage 5 (final polish)
- NEW emissive nodes in the main GLB, separate so the game can switch them on at night: em_night_windows (material EM_night_windows, emissiveFactor [1.0, 0.84, 0.5], 72 tris: single-face quads just inside the glazing on floors 2-4, about one window in four left dark) and em_lobby_glow (EM_lobby_glow, [1.0, 0.8, 0.42], 12 tris: the ground-floor lobby glazing). em_signage from stage 4 stays. If they are left visible in the day they read as yellow panels, so show them only at night.
- The opaque fallback (seafront_hotel_opaque_lowq.glb) has no night nodes (it keeps signage folded in as before). Glass variant 10,020 tris = fallback 9,936 + 84 night tris.
- Final tri check: see worst cases below. No geometry cuts. No detail-pass feedback was received for stage 4, so the detail pass is limited to the night nodes.
- The material count in the glass variant is now 8 (vertex_color, glass_f1..f4, EM_hotel_signage, EM_night_windows, EM_lobby_glow).

## Loading structure
- glb/seafront_hotel.glb (always loaded): shell, facade, per-floor glass nodes glass_f1..f4, door_L/door_R + doors_open animation, GF lobby and the GF-F2 stair, NEW emissive node em_signage (material EM_hotel_signage). 10,020 tris including doors (84 of them in the night nodes). Fallback glb/seafront_hotel_opaque_lowq.glb: one material, 9,936 tris.
- glb/seafront_hotel_interior_f2.glb, _f3.glb, _f4.glb (per floor, on demand): 2,292 / 2,504 / 2,596 tris including their 3 room doors. F4 now includes the stair up to the roof.
- NEW glb/seafront_hotel_interior_boh.glb (GF back-of-house, load with the lobby): 356 tris. Furniture and the inner partitions of the office, kitchen and laundry. Without it the back-right GF block is an empty room.
- NEW glb/seafront_hotel_interior_roof.glb (roof level, load when going up the F4 stair or standing on the roof): 388 tris. Stair housing, view deck, plant, flight B rails of the roof stair.
- All GLBs share the building-centre origin. One collider JSON for all levels (level 4 = roof, floor y 13.1).
- Tri counts are corrected to include door meshes (read from the GLB accessors). Stage 3 corrected: main 10,104, f2 2,404, f3 2,536, f4 2,124 (Hotaru's counts).
- Worst cases: main + f4 = 12,616; main + f3 = 12,524; main + f4 + roof (only at the top of the roof stair) = 13,004; main + boh = 10,376. Stage 3 worst case was 12,640 (accepted by Akari). Stage 4 added about +900 tris in total over all files.

## Changes
- Handrails: no rail piece rises above the next floor. Flight A rails (up to 0.88 m over the tread) stay in the chunk of the floor they start on (top y 6.27 / 9.37 / 11.85). Flight B rails, which end 0.88 m above the arrival floor, moved into the chunk of that arrival floor (f3 / f4 / roof). The f2 chunk no longer has anything above 6.9 m. Hole guard rails stay 0.9 m above their own floor. If the f3/f4/roof chunk is not loaded, flight B has no rail.
- F3 and F4 differ from F2. F3: twin single beds head to the outer wall, sofa nook with coffee table instead of the desk, R2 mirrored (bathroom west). F4: king bed with its head on the front window wall and two nightstands, desk on the outer wall, R2 with one king bed. The bathrooms, wardrobes and walls are the same as F2.
- Back-of-house (GF, chunk boh): office (desk, chair, 2 filing cabinets, safe, shelves, board), kitchen (counter, stove with hood, sink, fridge, bin), laundry (washer, dryer, folding table, linen shelves, basket). Door gaps 0.9 m: lobby to office x 3.0..3.9 (z 1.5), office to kitchen z 2.2..3.1 (x 4.7), laundry to kitchen x 4.76..5.6 (z 3.1). The existing back service door (x 5.5..6.5) now leads into the laundry.
- Roof access: core_D stair F4 to roof (8+8 risers of 0.194 m), openings in the F4 ceiling and the roof slab, housing with a 1.1 m door onto the roof. The roof level has a view deck facing the sea, 2 benches, 2 planters, 2 AC units and a water tank (moved from the main GLB). Parapet is 0.5 m above the roof, the view is over it. Colliders: housing walls and roof furniture on level 4.
- Signage and lighting: emissive faces (EM_hotel_signage, emissiveFactor [1.0, 0.85, 0.5]) on the roofline band, canopy fascia, blade sign (both sides), side signs and back door sign, canopy underlight patches, 4 wall-wash uplight patches, forecourt lamp heads. Signs stay blank (no text). The emissive node is one single-face quad per light, 32 tris. 4 uplight housings are opaque.
- Colliders: stage 4, levels_slab_top_y now has 5 entries (roof 13.1). 105 furniture boxes, stairs_runs core_A, B, C, D. Roof slab is 4 boxes around the opening.

## Untested
Godot import, chunk loading and instancing, collisions, walking the stairs, the emissive look at night, door animation, glass sorting.
