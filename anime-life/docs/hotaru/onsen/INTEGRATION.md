# Hills + onsen v1 (ONS1 lot, pond, backdrop hills)
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid, 0.5 lit/glow: shoji panes, round window, lanterns). COLOR_0 exported as VEC4.
- Y-up, meters, origin center-base.
- ons_bathhouse (1,038 tris): fits ONS1 (23x8) with ~1 m margin; footprint 21 x 7 plus eaves (23.2 x 9.2 incl eaves - note the eaves overhang the lot by ~0.6 m on the long sides; trim eave slabs if that is a problem). Faces file -Z (Blender +Y): unrotated, the entrance/noren side faces south (+Z world). Long axis along X, matching the lot.
- ons_pond (616 tris): hot spring pond, rock ring r~6.5, water disc r 5.6 + milky centre, steam puffs, guard fence on the back arc, stool/buckets/stepping stones. Sized for the r7 pond spot at (-270,205).
- hill_r20 (100 tris, 6 m tall), hill_r40 (120 tris, 10 m), hill_r80 (140 tris, 16 m): smooth low-poly grass domes, elliptical footprint 1.25:1 along file X. Bottom half sits below z=0 - sink them into the terrain. r80's full footprint is about 200 x 160 m for the backdrop hills near (-290,190); use r20/r40 for smaller bumps.
- Water discs are vertex-colored solid; if you want the animated water shader, reassign those faces in Godot (they are the two lowest discs in ons_pond).
- tris.json has the counts. Rendered in Blender only, not tested in Godot.
