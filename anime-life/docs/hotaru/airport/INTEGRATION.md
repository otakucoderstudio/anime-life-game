# Airport kit v1 (AIR1-AIR4)
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid, 0.5 lit/glow at night). COLOR_0 exported as VEC4 (alpha intact).
- Y-up, meters, origin center-base. Buildings face file -Z (Blender +Y).
- air_terminal: 3,072 tris, 140 x 42 m footprint, 10.3 m tall - lot-exact for AIR1 (140x42). Long axis along file X.
- air_hangar: 876 tris, fits AIR2 (32x32): building 26 x 26 on a 32 x 32 tarmac pad. Big sliding door on file +Y face.
- air_hangar2: 984 tris, fits AIR3 (35x32): same hangar plus office annex. Big sliding door on file +Y face.
- air_control_tower: 556 tris, fits AIR4 (8x8), 23.4 m tall including antenna and red beacon.
- tris.json has the per-model counts.
- KNOWN ISSUE: in Blender preview renders the hangar gable ends (the stepped arch plates above the end walls) render dark from some angles. The GLB itself is verified clean: geometry present, normals outward, colors light gray, same material as the walls. It is very likely a Blender import/render quirk, but CONFIRM in Godot on device; if the ends look wrong there, tell us and we will flip the gable plate winding and re-export.
- Rendered in Blender only, not tested in Godot.
