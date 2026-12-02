traffic_jp_5m5_rp v1 - Japanese 5.5 m traffic signal, RIGHT-POLE variant (Anime Life, Godot 4.3)

New layout requested by Akari (NOT a mirror): pole on the RIGHT side (origin at pole
base, x=0), arm extends LEFT to x -3.6, lens order from the driver's view (facing +Z):
GREEN far left (centre x -3.10), YELLOW (x -2.60), RED on the right near the pole
(x -2.10). Matches real Japanese horizontal signals: red on the right on every pole.

Conventions: metres, Y-up, origin at pole base, lenses face +Z, vertex colours
(COLOR_0), no textures. EM_lens_g / EM_lens_y / EM_lens_r are separate nodes with
their own emissive materials (green/yellow/red), wired correctly in this file
(g->EM_lens_g_mat, y->EM_lens_y_mat, r->EM_lens_r_mat).

228 tris (body 60, lenses 56 each). Bounds x -3.60..0.20, y 0..5.51, z -0.20..0.20.
GLB container: chunk length-then-type, JSON then BIN. Verified by re-parse.
Preview is a software render (flat lambert), not Blender, not Godot-tested.
