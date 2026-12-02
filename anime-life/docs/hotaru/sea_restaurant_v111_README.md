# sea_restaurant_pavilion v1.1.1 (Anime Life, Godot 4.3)

**v1.1.1 = v1.1 with one fix: wall colours.** In v1 and v1.1 the wall builder put the exterior colour on the inward-facing surface, so the outside carried the interior-wall colour (sage dado gradient) and the cream / seafoam / grime gradient sat on the inside. v1.1.1 swaps them. Geometry, tris (7,558), nodes, materials, glass, door clip and colliders are identical to v1.1; only COLOR_0 on wall faces changed, so the GLB hashes changed. Everything below is otherwise v1.1 text. Previous v1.1 GLB sha256 b9757c065afe2d35058c8b6cd7def268c37acf32bfca303b4a17e09066aecafb (opaque 1981b9909a6634407aa2c65cc48323ca1bf505af18c7ef7a7fbfd7c27fa15308).

Seafront restaurant pavilion for lot SEA2, detail + colour pass on v1 (order from Akari, v1 rated 6.5/10; Hotaru's v1 review applied). Game files only: nothing installed, no PR, no accounts, no money. Zip: anime-life-seafront-restaurant-v1.1.1.zip. Do not install over v1 until Hotaru has reviewed.

## What changed from v1
1. **GLB container fixed.** v1 wrote each chunk header type-then-length. v1.1 writes length then type (glTF 2.0 order) for both the JSON and BIN chunks. Checked from the raw bytes at offset 12 (uint32 length, then "JSON") and at the BIN header, and by a strict reader in src/verify.py (magic, version, total length, chunk order, 4-byte alignment, accessor bounds, index range).
2. **Material rule changed (ordered by Akari).** The single-material rule is now: ONE opaque vertex-colour material ("vertex_color", COLOR_0, doubleSided, roughness 0.9) plus ONE glass material ("glass", alphaMode BLEND, base alpha 0.38, doubleSided, roughness 0.08, vertex colour tints it). No textures, no UCX nodes.
   - Glass is its own node "glass" (child of the root) so it can be swapped. Door glass lites are a second primitive (glass material) inside door_L and door_R so they slide with the doors. Glass has no collision (collider JSON has no glazing boxes beyond the wall boxes).
   - **Opaque fallback:** glb/sea_restaurant_pavilion_opaque_lowq.glb. Same geometry, tris, nodes (minus the glass node), door_L/door_R and doors_open clip, but ONE material only: glass is folded into the opaque primitive as solid pale blue gradient. Use it if blend sorting or cost is a problem. It is the same mesh, not a reduced one ("lowq" refers to the glass quality only).
3. **Detail:** window and door frames with stone sills on all 18 openings (teal upper floor, timber lower floor, navy door/service door), corner quoins, stone coping, teal roof-edge accent, belt course and plinth cap line on the side walls, timber pilasters on the side walls, downspouts (4 side, 2 back), standing-seam roof strips, striped valance on the pergola front beam, pergola slats and base plates, terrace planters with bushes, entrance lanterns.
4. **Signage areas (all text-free):** parapet sign (teal rule + mustard end caps), fascia sign above the entrance, two hanging blade signs on the pergola, a terrace menu board (slate), frosted bands and a blank logo patch on the ground-floor glass, a blank sign band on each side wall, a blank staff plate over the service door, three blank slate menu boards over the counter hatch.
5. **Furniture / kitchen:** chairs rebuilt with legs, cushion colours and backs (the v1 chairs were floating blocks); runners, vases and flowers on all 13 tables; 6 bar stools, espresso machine, pastry case, till; kitchen extractor hood and duct, prep island with board and pots, double oven, tile backsplash band, taps, fridge handles, bottles and jars on the shelves; potted plants; rooftop AC louvres, skylight, hatch and plant box.
6. **COLOR_0 variation:** exterior walls subdivided (2.5 x 1.9 m patches) with value noise, ground-floor warm cream with a grime gradient near the plinth and pale seafoam upper floor; interior walls with a sage dado gradient and noise; timber, deck, stone, steel and navy boxes get a per-box tone jitter; deck and floors are split into plank strips with tone variation; roof in seam strips; rugs and cushions in a 6-colour accent palette; glass has a vertical gradient.
7. **v1 bugs found and fixed:** the back upper-floor glass panes did not match their wall holes (one pane was 2.5 m off); the service door hole (x -7.8..-6.8 in the comment) was actually at x -3.2..-2.2 and blocked by the kitchen counter, so the hole moved to x -7.8..-6.8, a door leaf and step were added, and the back counter and shelves were shortened (x -6.3..6.0 / -6.3..2.0) to leave a passage. Terrace fascia and blade signs pulled in so nothing passes the lot edge z -10.0 local (-184 world); v1 poked out 6 cm.

## Conventions (unchanged)
Metres, Y-up, origin at building centre on the ground. Front faces -Z (terrace, entrance and glazing on the sea-facing -Z side, confirmed). Placement: lot SEA2, centre (139, 0, -174), yaw 0 (placement_sea2.csv).

## Dimensions
Building 20.0 x 12.0 m, two floors, total height 8.5 m (coping top 8.50, rooftop items below). Terrace 20 x 4 m, deck top +0.35. Bounds (local): x -10.43..10.43 (quoins), y 0..8.50, z -10.00..6.43 (quoins and downspouts on the back).

## Door animation (unchanged)
Clip "doors_open", 25 keys, t = (frame-1)/24 s, 1.0 s, LINEAR, door_L -1.15 m and door_R +1.15 m on X (translation channels on nodes door_L, door_R under node "door"). Verified from the file.

## Colliders (glb/sea_restaurant_pavilion_colliders.json)
53 box shapes (42 in v1): {type "box", centre, size (full), rotation_deg}. Two rotated boxes (stair ramp and rail, -30.37 deg X). Changes: kitchen counter shortened, added prep island, double oven, 6 bar stools, 3 terrace planters. Decor with no collision: chairs, cushions, table dressing, signs, frames, quoins, valance, hood, glass.

## Tris
Visual total 7,558: main 7,406 (54 of them glass, on the glass node), door_L 76 (12 glass), door_R 76 (12 glass); 78 glass tris in all. Ceiling 8,000: PASS. v1 was 3,760.

## Untested / assumptions
- Not tested in Godot: import, alpha-blend sorting of the glass node, animation playback, collider import. Previews are our own z-buffer software renders (flat lambert, glass drawn at alpha 0.38 over the opaque pass), not engine screenshots.
- Glass transparency depends on Godot honouring material alphaMode BLEND with vertex colour; if sorting artefacts show against the interior, use the opaque fallback GLB.
- doors_open slide direction/timing is our reading of the villa-gate precedent; easy to retime in-engine.
- Overlap check: H6 hotel x 85..113, z -182..-164 and boardwalk edge z -184.94 are the figures Hotaru reported from map_v7 (we do not hold map_v7); 16 m clear of H6, terrace edge 0.94 m from the boardwalk and 2 m from the sea per that report. Sheet 4 uses them.
- Quoins and downspouts extend 0.13 m past the 20 m footprint on x and 0.13 m on +Z; inside the lot margins.
- Wall noise is per-vertex on the subdivided patches; the look under Godot lighting will be smoother than the flat-lambert previews.

## Files
- glb/sea_restaurant_pavilion.glb (glass node + glass material), glb/sea_restaurant_pavilion_opaque_lowq.glb (one material), glb/sea_restaurant_pavilion_colliders.json
- placement_sea2.csv, verify_report.txt, manifest.json (sha256 of every file, v1 vs v1.1 hashes)
- ../src/ gen.py (model + GLB + colliders), render.py, plan.py, verify.py (render.py/plan.py write to /downloads/sea_restaurant_v2; adjust paths to re-run, they point at /downloads/sea_restaurant_v111)
- ../sheets/ sheet1..7, side_elev_px.png, before_after_A_exterior.png, before_after_B_interior.png
