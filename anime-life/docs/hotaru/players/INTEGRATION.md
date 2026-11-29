# Player characters v1 (female + male), self-made, rigged
Files: player_female.glb (1.62 m, 3,256 tris), player_male.glb (1.74 m, 2,904 tris). Each: 1 mesh, 1 primitive, 1 material, vertex colours (COLOR_0, alpha 0.1 = solid per prop.gdshader), 1 skin, 18 bones, rigid skinning (one bone per part).
FRONT IS FILE +Z (glTF/VRM standard, like fumi/shino). This is the opposite of our buildings and vehicles (front -Z). Y-up, metres, origin between the feet at floor level.
Animations (5, in the GLB): idle (90 f loop), walk (30 f loop), run (20 f loop), sit (30 f hold, root dips 0.45 m: put it on a seat of about 0.45 m), wave (60 f, right arm, plays once). Frame rate 30. Root motion is not baked: move the node yourself.
Bones: root, hips, spine, chest, neck, head, upperarm/forearm/hand .L/.R, thigh/shin/foot .L/.R.
Limits: v1, one pass. Low-poly stiff blocky look (no fingers, no face animation, skirt is rigid so thighs can clip it when sitting). Previews are Blender renders; not yet tested in a live Godot scene. Height range fits V2.0 (1.60-1.85 m).
