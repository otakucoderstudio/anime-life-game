# corporate_office_tower (C1) - final v1 (exterior, ground-floor lobby, floor 3 open-plan office, roof)
Game files only. NOT Godot-tested (our own software renders). Built from the spec text as data, nothing installed.

## Files
- glb/corporate_office_tower.glb: 7,788 tris including doors (main 7,346, lit_floors 120, ceiling_lights 210, doors 56+56). Materials: vertex_color (opaque), glass (BLEND 0.4), EM_lit_floors (BLEND 0.5, emissiveFactor [1.0, 0.88, 0.55]), EM_ceiling_lights (opaque, emissiveFactor [1.0, 0.95, 0.75]). Nodes: root, door > door_L + door_R, glass, lit_floors, ceiling_lights. Animation doors_open: 25 keys, 1.0 s, LINEAR, 1.0 m slide each leaf (2.0 m double door).
- glb/corporate_office_tower_opaque_lowq.glb: fallback, one material, 7,788 tris (glass, lit floors and ceiling lights folded in).
- glb/corporate_office_tower_colliders.json: boxes {centre, size}, GLB-local, y absolute from the ground. Fields: extent_x 18, extent_z 12, levels_slab_top_y [0, 4.0, 7.25, 10.5, 13.75], walls, slabs, props_exterior, interior_walls (15), furniture (32), stairs_runs (1: core_stairs, level 0 to 2). Interior walls and furniture carry a 0-based level into levels_slab_top_y, y up from that level's floor.
- placement_c1.csv: lot C1, centre (141, 0, -124), yaw 0.
- manifest.json (sha256 and bytes), verify_report.txt (strict reader, 42 checks PASS).

## What is built
- Exterior: 18 x 12 m, 5 floors (slab tops 0 / 4.0 / 7.25 / 10.5 / 13.75, roof slab 17.0, parapet 17.5, crown screen top 19.6 m). Roof: paver carpet, 12 solar panels on legs in 2 rows, hatch, teal walkway stripe, lift overrun, 3 plant units, tank, antenna.. Grey-blue curtain wall, fins and blade fins, teal spandrel accents, sunshades, back core with 3 slits, entrance canopy, blank signs, ground-floor retail strip (empty shops, awnings, display plinths), plaza 16 x 8 m, flagpoles. Floors 2, 4, 5 use the lit_floors glow layer.
- Ground-floor lobby: reception desk and feature wall, waiting corner, second seating group and directory totem, lift core (decorative, 2 car doors), stair core with U-stair (18 + 18 steps, riser 0.2014, tread 0.20, landing at y 3.625), finished ceiling with cove and emissive light panels (ceiling_lights node).
- Slab openings: stair opening x 4.3..8.0, z 1.4..5.7 in the 4.0 and 7.25 slabs, with rails on floor 2 (front and west edges) and floor 3 (front with a 1.2 m arrival gap at x 6.4..7.6, and west edge).
- Floor 2: carpet, desk rows and planters (floor 2 furniture has colliders, level 1), so the shaft is closed.
- Floor 3: open-plan office, 4 x 2 desk clusters, 2 glass-topped meeting rooms, kitchenette, lift core with doors, emissive ceiling light panels.
- Colliders: walls, slabs (with the openings), exterior props including awning posts and shop plinths, interior walls (lift cores, stair shaft wall, reception wall, meeting room walls with door gaps, opening rails), lobby, floor 2 and floor 3 furniture, stairs_runs.

## Placement and lot check
Lot C1 x 124..158, z -138..-114: building body x 132..150, z -130..-118 (8 m side margins, 4 m back strip), plaza z -138..-130. Live map_v7 overlap check by Hotaru: PASS (plaza edge 0.1 m from the avenue_3 sidewalk, east_street_2 sidewalk 0.1 m from the lot, tight but legal).

## Status
Nothing planned. Untested: Godot import, collisions, stair walkability, door animation, glass sorting, emissive look.
