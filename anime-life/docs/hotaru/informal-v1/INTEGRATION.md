# Informal house kits v1 (8 houses + Hotel A LOD1)
- One GLB = one mesh = one material, vertex-colored per prop.gdshader (COLOR.a<0.25 solid, 0.5 lit).
- Y-up, meters, origin center-base. Doors face file -Z (Blender +Y). North-row lots: no rotation. South-row lots: rotate 180 deg on Y so doors face the lane.
- Bounding boxes (incl. balconies, awnings, stairs) are 5.8-7.7 W x 7.2-8.5 D m. Walls alone are 5.2-6.4 x 6-7 m. Balcony, awning and stair parts may overhang the 7 m pitch (up to 8.5 m deep), so keep lanes clear or accept overlap. Mix the 8 kits across the 567 lots with random choice and 0/180 rotation.
- tris in informal_pkg tris list; 280-1,408 each. hotel_a_tower_lod1 = 156 tris, 22 x 18 x ~38 m, use beyond ~150 m.
- Rendered in Blender only, not tested in Godot.
