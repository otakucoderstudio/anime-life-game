# East town house kits v1 (6 variants, 7 x 8 m lots, second alley district)
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid, 0.5 lit windows/signs). COLOR_0 exported as VEC4.
- Y-up, meters, origin center-base. Front (door side) = file -Z (Blender +Y). North-row lots: no rotation. South-row lots: rotate 180 deg on Y so doors face the lane.
- Same lot as old town (7 x 8 m, 1 m front garden strip) but a deliberately different look: mono-pitch shed roofs with fascia + corrugation ribs, dormer, ground-floor shopfronts with sign bands and striped awnings, water tank, laundry poles, downspouts, meter boxes.
- Variants: et_house_1_sand_shed (988 tris, 2F + balcony/laundry), et_house_2_brick_dormer (848, 2F + dormer + window awnings), et_house_3_shop_flat (692, 2F shop + water tank), et_house_4_green_bungalow (560, 1F, reversed slope), et_house_5_tall_rust (1216, 3F + balcony/laundry), et_house_6_corner_shop (608, 2F shop).
- Mix the 6 kits across the 96 lots with random choice and 0/180 rotation, like old town. Put the two shopfront houses (3, 6) on lane corners for a shotengai feel.
- tris.json has the counts. Rendered in Blender only, not tested in Godot.
