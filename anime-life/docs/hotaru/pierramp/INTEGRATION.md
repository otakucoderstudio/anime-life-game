# Pier access v1: steps + ramp for the beach end of sea_pier_40m (Fathi request 01:48)
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid). COLOR_0 exported as VEC4.
- Y-up, meters, origin center-base with z=0 at beach sand level. Both pieces run along file Y, low-y edge = pier side.
- pier_steps_8m (432 tris): 8 m wide (matches pier width), 3 risers of 0.433 m each (player max step-up 0.45), 0.5 m treads, nosing strips, side cheeks, stepped handrails at pier rail height. Footprint 8 x 1.5.
- pier_ramp_8m (348 tris): 8 m wide sloped ramp, 3.2 m run (about 22 deg), grip slats, side curbs, support posts with footings, sloped handrails. Footprint 8 x 3.2.
- Placement: top edge (y=0 side) flush against the beach end of sea_pier_40m, centered on the pier centerline; pier deck top is exactly 1.3 m above beach level, so with z=0 at sand level the last step / ramp end meets the deck flush.
- Same wood palette as the pier (deck brown, alternating planks, dark structure).
- tris.json has the counts. Rendered in Blender only, not tested in Godot.
