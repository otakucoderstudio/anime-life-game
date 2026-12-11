# Colliders v6: ingest notes (Anime Life side)

Docs-only copy of Hotaru's colliders v6 (README.txt, same folder). The game does NOT read these files yet. Exterior colliders still come from code (farfield.gd, district.gd) and interiors from docs/hotaru/colliders-v1/colliders.json. Wire one real feature per PR.

Left out on purpose:
- train_car_20_v2, train_head_20_v2: no walkable train exists in the game.
- road_bridge_deck_20, road_bridge_ramp_40, road_bridge_wood_10: no road bridge in the game.

Kept but unused: road_checkpoint_20 (no checkpoint model in the game either), mc_garage_ramp, pier ramps and steps.

v5 files superseded by v6 (from the v6 README): et_house_* (v1 to v2 rebuilds), air_hangar_*, air_tower*, pri_* wall pieces (now wallfence naming). The prison v3 pack ships its own colliders and is already wired (data/prison_v3.json).

Checked by Instinct (file level only, not tested in Godot): 83 entries, 0 to 30 boxes each, none over 30, no zero or negative sizes. Shop exteriors fit their GLB bounds within 0.05 m.

v6.1 (Hotaru): ramen exterior side boxes now stop at the mesh bounds x +/-3.45. README.txt in this folder is the v6.1 README.
