# Model realism proposal (anime-realistic, phone-friendly)

Docs only. No model, scene or script files were changed. Branch base: `release/apk-m5` (commit 1e8e601).
Scope: all 247 `.glb` files under `anime-life/assets/models/`, plus the render settings in `project.godot`, `world/main.gd`, `quality/quality.gd`.
Numbers below come from parsing the GLB headers (JSON chunk) with a script. I did not open the models in Blender or Godot and did not see in-game renders, so visual judgements are inferred from the data, not from screenshots.

## 1. What the models are today (measured)

| Fact | Value |
|---|---|
| GLB files | 247 (all exported by Blender glTF I/O 4.2.x) |
| Total triangles (sum of every file, not what is on screen at once) | about 618,000 |
| Total GLB size | about 43.5 MB |
| Files with an embedded texture | 2 (`chars/fumi.glb`, `chars/player_hero_v3.glb`) |
| Materials | 263 total, 246 files carry exactly 1 material |
| Material style | Almost all are `<name>_vcol`: vertex color only, roughness 0.85, metallic 0, no base color, normal, roughness or emissive textures |
| Vertex attributes | POSITION, NORMAL, COLOR_0 on every mesh. TEXCOORD_0 on only 18 meshes (the two textured characters) |
| Skinned meshes | 6 files (characters). 26 animations total (idle, run, sit, walk, wave on the player models) |
| Vehicle LODs | `_lod1`, `_lod2` exist (e.g. `car_taxi` 4,928 / 1,068 / 308 tris) |
| Building LODs | Only one seen (`informal/hotel_a_tower_lod1.glb`) |

Triangles by folder (files / total tris / biggest file):
chars 6 / 87k / 39.5k, interiors_v3 19 / 114k / 19.4k, interiors 14 / 96k / 17.5k, vehicles 34 / 81k / 7.0k, exteriors_v3 53 / 77k / 10.5k, layout 15 / 41k / 9.1k, rail 13 / 27k / 6.4k, seafront 10 / 26k / 7.0k, prison 6 / 13k / 5.3k, corporate 3 / 11k / 4.1k, military 7 / 10k / 2.9k, informal 9 / 7k / 1.4k, airport 4 / 5.5k / 3.1k, easttown 6 / 4.9k / 1.2k, oldtown 6 / 4.7k / 0.9k, roadkit 5 / 3.9k / 3.1k, onsen 5 / 2k / 1.0k, walls 8 / 1.7k, props 12 / 1.8k / 0.3k, boardwalk 3 / 1.0k, roadfit 7 / 1.1k, pier 2 / 0.8k.

Render setup (from code): Godot `gl_compatibility` renderer (also for mobile), sun light energy 0.6 at (-55, 30, 0), flat ambient color 0.45, light fog, sun shadows only when the quality tier allows, shadow distance 40 m, most world materials use `SHADING_MODE_PER_VERTEX` with vertex colors, quality tiers Economy 720p / Balanced 900p / High native, with an `outline` flag on High only. Many far-field meshes cast no shadow. Characters cast no shadow (`character.gd`, `character_fumi.gd`).

## 2. Diagnosis: why it does not read as Genshin-level

1. Flat, untextured surfaces. Buildings, props and interiors are single-material vertex-color meshes. There is no texture detail (no windows trim, plaster, tile, wood grain, signage), so surfaces look like clean plastic blocks.
2. No stylized shading. Everything is lit by one sun plus flat ambient with default (Lambert-like) response. Genshin-like looks rely on toon ramps, soft shadow color, rim light and outlines.
3. Characters are inconsistent. `fumi.glb` is a textured, multi-material anime character with 39.5k tris and 17 materials. The player models are about 6.4k to 17.9k tris, vertex-color only (hero v3 has one 1024 face texture). They do not match each other in style or cost.
4. Detail is geometry-only and uneven. Props are very low (bench 108 tris, trees 224 tris), while a few interiors hit 15k to 19k tris. Props and trees will look blocky next to detailed characters.
5. Vertex-color only means no per-pixel detail, so baked lighting/AO is the only place to add richness.

## 3. Targets for phones

Budgets are proposals to agree on with Hotaru, not measured limits of the game. Please check them on the lowest target phone before locking.

| Asset type | Tris (LOD0) | Materials | Textures |
|---|---|---|---|
| Hero character (player, key NPCs) | 15k to 25k body + hair + face | 4 to 6 (body, face, hair, cloth, eyes) | 1024 or 2048 atlas per character; face and eyes can be 512 to 1024 |
| Background NPC | 6k to 10k | 2 to 3 | 512 to 1024 shared atlas |
| Vehicle | 5k to 8k (keep existing LOD1/LOD2 approach) | 2 to 3 | 512 to 1024 atlas |
| Shop/house exterior | 5k to 10k | 2 to 4 | one 1024 to 2048 trim/atlas shared across many buildings |
| Interior room | 8k to 15k (hide and cull inside) | 2 to 4 | 1024 to 2048 shared atlas plus baked lightmap |
| Props / street furniture | 300 to 1.5k | 1 (shared atlas) | one 1024 prop atlas |
| Trees (sakura, zelkova) | 1k to 3k with alpha-card leaves | 2 | 512 leaf atlas |
| Whole visible scene on screen | about 150k to 300k tris | n/a | n/a |

Texture rules: ASTC (project already enables `import_etc2_astc`), power-of-two sizes, mipmaps on, a shared atlas per district to reduce draw calls, avoid alpha-blend (use alpha-scissor/hash for leaves, fences, hair cards), keep skinning at 4 influences and at most about 60 bones per character (the player skeleton today has 18 joints, `fumi` has 117).

## 4. How to get the look

### 4.1 Characters
- Keep `fumi.glb` as the style reference: separate face, eye (iris, highlight, white), brow, lash and hair materials is the right structure for anime faces. Her 117-joint skeleton and 39.5k tris are heavy for phones: add a reduced LOD1 (about 12k tris, merged materials, fewer joints) for distance.
- Bring the player models (`player_male_v5`, `player_female_v5`, `player_hero_v3`) to the same structure: a face texture with eyes/mouth, hair as layered cards or clumps with a hair-shine texture, cloth and skin split into separate materials.
- Faces: shape-key or bone-driven blink and small expressions if the budget allows. Keep normals on the face smooth and hand-edited so the shadow terminator is clean.
- Add a vertex-color or texture mask for outline thickness. Inverted-hull outline (a second pass, 1 to 2 px) on characters only, High tier and maybe Balanced.

### 4.2 Environments
- Replace pure vertex color with a small shared trim/atlas texture per district (plaster, tile, wood, asphalt, glass). Keep vertex color as a tint/AO multiplier so the existing meshes still work.
- Add a second UV set (UV2) and bake ambient occlusion and soft light into a lightmap for interiors; this is cheap at runtime and gives most of the "painted" Genshin look.
- Hand-painted style textures: soft gradients on walls (dirty bottom, lighter top), visible but low-contrast edge wear on corners, warm window light cards at night.
- Windows and signs: emissive material (the files have no emissive today) so shops glow at dusk.
- Grass, hedges, trees: card-based foliage with a toon-shaded leaf texture, color variation by vertex color.

### 4.3 Materials and shading (Godot side, no model change needed)
- Add one shared toon `ShaderMaterial` (or `light()` function) with a 2 to 3 step ramp, soft shadow tint (purple/blue rather than black), and a rim term. Works in `gl_compatibility`.
- Move off `SHADING_MODE_PER_VERTEX` for characters and hero buildings once they have textures. Keep per-vertex for far-field.
- Consider a spec/roughness value higher than 0.85 only for glass, wet asphalt and metals. Everything else can stay matte.

### 4.4 Lighting hints
- Sun: warmer color (about 1.0, 0.93, 0.82), energy up from 0.6 to roughly 1.0 to 1.2, lower angle (-35 to -45 degrees) for longer, softer shadows. Check on device.
- Ambient: use a sky-gradient ambient instead of one flat color (cooler from above, warmer from ground bounce).
- Shadows: add a simple blob or low-res shadow for characters (they cast none today). Keep shadow distance small (40 m is fine) and use a single cascade on mobile.
- Fog and sky: gradient sky with a soft horizon haze; the current plain background color is the biggest cheap win for mood.
- Post: in `gl_compatibility` there is no SSAO/SSR. Use light bloom on emissives, color grading (slight saturation and contrast lift) and a vignette if tested as affordable.
- Interiors: baked lightmaps plus 1 to 2 cheap omni lights per room; keep `int_shadows` only on Balanced and High as now.

## 5. Priorities

1. Lighting and sky/fog changes in `world/main.gd` (no model request needed). Biggest look gain per cost.
2. Toon shader and character outline (code only).
3. Hero characters: unify player models with the `fumi` structure (Hotaru request A).
4. District trim textures and UV for the most-seen buildings: `layout/*` shops and houses, `exteriors_v3/*` (request B).
5. Interior lightmaps (UV2 + baked AO) for `interiors_v3/*` (request C).
6. Props and trees: more detail and a shared atlas (request D).
7. LODs for large buildings and for `fumi` (request E).

## 6. Requests for Hotaru (nothing was edited; all changes go through her)

A. Characters: rebuild `player_male_v5`, `player_female_v5`, `player_hero_v3` with the same material split as `fumi` (skin, face, eyes, brow, lash, hair, cloth), a 1024 face/eye texture, 15k to 25k tris, one LOD1 at about 40 percent. Keep the current 18-joint skeleton and the animations idle, run, sit, walk, wave so existing code keeps working.
B. Exteriors: add UV0 and a shared 1024 to 2048 trim atlas to `layout/shop_*`, `layout/house_*`, `layout/apartment_*` and the `exteriors_v3/ext_*` buildings. Keep the vertex color as a tint. Keep file names and node names.
C. Interiors: add UV2 and a baked AO/light map for `interiors_v3/*` and `interiors/*` (konbini, cafe, library, classroom, home rooms). Mark window and lamp surfaces as a separate emissive material.
D. Props and trees: raise `tree_sakura`, `tree_zelkova` (224 tris each now) to about 1k to 3k with leaf cards, add details to the 108-tri bench and other street furniture, put them on one prop atlas.
E. LODs: provide `_lod1` for buildings above 5k tris (exteriors_v3, interiors only if visible from outside, seafront, rail) and for `fumi`.
F. Export rules: glTF 2.0, ASTC-friendly power-of-two textures, no alpha-blend materials where alpha-clip works, embedded or neighbor textures following the existing `fumi_*.jpg` pattern, same file and node names so no scene paths break.
G. Please send a few reference renders or the .blend files for two or three hero assets (one character, one shop, one interior) so the target style can be agreed before bulk work.

## 7. What I could not check
- Actual in-game appearance, frame rate, memory use or device targets: no build was run.
- Textures of the 2 textured models were only checked by size (fumi sample textures 512x512 JPG, hero face 1024x1024 PNG).
- I did not inspect `.import` settings in detail, collider files, or the V2.0 text doc in `docs/hotaru/`.
- Budgets in section 3 are proposals, not requirements measured on a device.
