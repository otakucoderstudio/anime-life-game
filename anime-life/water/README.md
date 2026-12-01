# Anime Life water v3 (round 3 of 5, built on v2)
Godot 4.3, GL Compatibility. Copy the `water/` folder into the project root (paths are `res://water/...`).

## Contents
- shaders/water.gdshader  FULL: depth colour gradient (shallow/mid/deep), two-scroll wave normals, fresnel sky reflection (horizon->zenith), toon stepped sun glint, scrolling shore foam, small vertex swell, night dim via global `night`.
- shaders/water_lite.gdshader  LITE fallback: unshaded, 1 texture fetch, no normals, no vertex motion, depth gradient + foam + highlight lines + night dim.
- textures/water_normal.png (256, tileable), water_foam.png (256 RGBA tileable), water_lite.png (128 tileable). Generated procedurally (FFT noise), no third-party art.
- materials/water_full.tres, water_lite.tres  ready ShaderMaterials.
- meshes/water_tile_64m_deep.glb  64x64 m, 16x16 grid (512 tris), surface at y=-0.35 baked, COLOR_0 = (1,0,0,0.5) = deep. One mesh, one material.
- tools/water_builder.gd  builds a water mesh for ANY outline (marina basin, river, sea strip) with shore depth in vertex colour.
- tools/test_scene/  the Godot scene I used for the screenshots.

## How to apply
1. Open water bodies in the map as outlines in world XZ (PackedVector2Array), then:
   `var w := WaterBuilder.build(poly, load("res://water/materials/water_full.tres")); add_child(w)`
   Defaults: level -0.35, cell 2 m, shore_width 10 m (depth 0 at bank, 1 at 10 m out). Cells tuck ~1 cell under the bank, so banks must be above -0.35.
2. Open sea: use the 64 m tile (all deep) tiled, or build one big outline. Existing sea planes in main.gd (~lines 3012, 3057, 3089: PlaneMesh + StandardMaterial3D) can be swapped for the tile or a builder mesh.
3. Fallback: swap the material to water_lite.tres (same mesh). Suggest lite by a quality flag on weak phones.
4. `night` is read from the existing global shader uniform (already added in main.gd). Set `sun_dir` (direction light travels) to match your sun; default (-0.4,-0.7,-0.6).

## Main parameters (water.gdshader)
shallow/mid/deep_color, depth_curve (<1 widens shallow); sky_horizon/zenith, fresnel_power, reflect_strength; tile_size (m per normal repeat, 22), flow_a/flow_b, normal_strength (0.55), wave_height (0.06 m, 0 = flat), wave_speed; sun_dir, glint_threshold/soft; foam_width, foam_cut, foam_speed; night_tint, night_amount.

## Cost
Full: 2 normal fetches + 1 large-scale fetch + 1 foam fetch per pixel, no depth/screen texture, opaque (no transparency/refraction, no extra pass). One draw per water mesh. Lite: 1 fetch. Water mesh tris: tile 512; builder meshes ~ 8 tris per 2 m cell.

## PREFLIGHT / what is NOT done
- I did not place water on map_v7. I did not have water-body outlines from the map; builder takes outlines you supply. No positions were invented.
- Depth is a vertex-colour fake (distance to outline), not true scene depth. A hint_depth_texture version was not made (adds cost/risk on GL Compatibility).
- No transparency/refraction: you cannot see the seabed or boat hulls under water. Boat/pier foam rings are not included (rim foam only at the water edge).
- Verification: both shaders compiled and rendered in real Godot 4.3.stable (GL Compatibility, software llvmpipe via Xvfb), so the sheets are real engine renders, but on a test scene with unlit flat ground, not the game. Not tested on a phone GPU, not tested inside the game scene, performance numbers are not measured, only estimated from fetch counts. Mipmapped textures; some shimmer at grazing angles is possible.


## Round 2 changes
- water.gdshader: now TRANSPARENT (blend_mix): alpha_shallow 0.55 at the shore to alpha_deep 0.96 by depth, so the seabed/quay base shows near the bank. It needs ground or a seabed plane (e.g. flat plane at y -3) under the water, or the sky colour shows through. Reflection uses a calmer normal (less blotchy at grazing angles). water_lite also got alpha (0.6 -> 0.95).
- shaders/water_foam_ring.gdshader + materials/water_foam_ring.tres: foam ring decal for piers, boat hulls and posts. Put a flat PlaneMesh at water level +0.01, size = 2*half_size + 3.2 m, set half_size to the object's half extents; render_priority 2 so it draws over the water. Cost: one extra transparent quad per object, 1 texture fetch.
- water_bodies.csv: water bodies, each marked READ FROM DATA or PROPOSED. water_foam_rings.csv: ring targets from the marina CSV.
- Builder hint: for SEA_MAIN make the outline polygon extend ~60 m past the map edge on the non-shore sides (x, z=-270) so depth is 1 there and foam only appears along the z=-186 quay edge.
- Cost caveat: transparency costs overdraw on phones (one full-screen transparent layer at most); use water_lite when frame time is tight. No refraction (no screen texture read).
- Still untested: in-game scene, phone GPU, real performance. The sheet is a real Godot 4.3 render of a test scene (unlit flat ground, brown box pier, white box boat), software GL.


## Round 3 changes
- water.gdshader: fake refraction look without a screen texture: caustic lines on the shallow seabed (caustic_strength 0.28, caustic_scale 5, wobbled by the wave normal) and light absorption with depth (absorb 0.35). Cost: +2 fetches of the existing foam texture (6 fetches total incl. large-scale and foam). Set caustic_strength 0 to drop the look; the fetches stay unless you edit the shader.
- water_lite.gdshader: soft ripple shading instead of hard steps, smoother foam threshold, a faint sky tint at grazing angles (sky_amount), slightly richer colours. Still 1 texture fetch, no vertex work.
- True refraction (distorting what is under the water) needs the screen texture; not done on purpose (a full-screen copy on phones).
- Untested: in-game, phone GPU, real performance. Sheet = real Godot 4.3 test-scene renders (software GL).
