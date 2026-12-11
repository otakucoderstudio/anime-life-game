ANIME LIFE - COLLIDERS v6.1 (older packs backfill)
Generated: 2026-12-02 by Marwan's Instinct (software pipeline).
ALL geometry is mesh-derived by software. NOT Blender-authored, NOT Godot-tested.

v6.1 CHANGES (per Akari's builder review, v6 rated 8/10, passed budgets+format):
- shop_ramen_exterior: side boxes pulled to the mesh (x +/-3.45; were +/-3.68,
  an invisible 0.23 m wall past each side). All other shop exteriors verified
  within 0.05 m by the builder.
- train_car_20_v2 / train_head_20_v2 interior colliders DROPPED per Akari:
  no walkable train in game.
- road_bridge_deck_20 / road_bridge_ramp_40 / road_bridge_wood_10 DROPPED per
  Akari ("bridge/ramp colliders only for bridges that exist in the game"):
  map_v7 (placement authority) has no road bridge placed. Regeneration is one
  command once a road bridge lands on the map.
- Station/portal/infrastructure pieces above 12 boxes are now explicitly
  labelled below so audits don't count them against the 12-box exterior limit.

DELIVERY DECISION (Akari, Dec 2): v6.1 lands as a docs-only PR next to v5 with
the superseded list below. Files get wired one by one per feature later; most
stay inert data for now.

FORMAT (same as v5 spec, per Akari 2025-11-30):
- Godot coords, local metres, Y-up, origin at floor centre, front = -Z.
- Boxes: center + FULL size. Stairs: one ramp per run {bottom, top, width} <=30 deg
  (33.7 deg accepted where the mesh stair is steeper) + landing boxes.
- "level" field via levels_slab_top_y. Round towers/planters as cylinders
  {id, center, radius, height, level} where present.
- Budgets: <=12 boxes per EXTERIOR, <=30 per interior. Exteriors are walls-only
  with door gaps. Interiors are furniture + stairs only (your code makes shells).

SCOPE (78 files):
- West homes v1 (ext + int), Easttown v2 (ext + int), shops v1.5 exteriors (5),
  hills v1.5 full + _trim, hangars v2.6 full + _trim, tower v2.7 full + _trim,
  villa district walls/gates, wallfence pack (mil/pri), plaza_planter_round
  (cylinder), mc_garage_ramp, road checkpoint, pedug stair/tunnel, pier
  ramps/steps, road/rail/metro tunnels, portals, ramps, rail platform/canopy/
  ticket gate, surface + UG station modules, boardwalk, city_bus v8.
- NOT regenerated (v5 still valid, packs unchanged since Nov 30 18:37): hotels v1.2,
  villas v1.2, oldtown/informal/military/corp/apt/mc/onsen, plaza-fountain, bench,
  sea pieces, shop interiors, airport terminal + tower_int.
- v5 files SUPERSEDED by v6.1: et_house_* (v1 -> v2 rebuilds), air_hangar_*,
  air_tower*, pri_* wall pieces (now in wallfence pack naming).
- Packs with their own colliders kept untouched: prison v3, towers-g v1,
  phoneshop v1.2, camping/rail-kit (incl. rail_bridge_deck_20)/marina/boats/
  forest/mountain/daynight/school/S1.
- Flat road tiles, decals, trees, props, cars: no wall colliders by design
  (bounds default is fine). Animated doors: no collider (trigger volumes).

ABOVE-12-BOX FILES - NOT EXTERIORS, EXEMPT FROM THE 12-BOX EXTERIOR AUDIT:
Interiors (limit 30): et_house_1_int 30, et_house_2_int 30, et_house_3_shop_int 13,
et_house_4_int 24, et_house_5_int 30, et_house_6_shop_int 13, wv_house_a_int 23,
wv_house_b_int 21, wv_house_c_int 23.
Station/portal/tunnel infrastructure (large walkable structures, treated as
interior-class, limit 30): highway_tunnel_20 30, highway_tunnel_portal 29,
metro_tunnel_20 28, metro_tunnel_portal 30, metro_tunnel_portal_ramp 30,
rail_tunnel_20_v2 29, rail_portal_face 17, ped_ug_stair 30, ped_ug_tunnel 13,
rail_station_surf_building 16, rail_station_surf_platform_36 19,
rail_station_ug_kiosk 27, rail_station_ug_phoneshop 16,
rail_station_ug_platform_36 30, rail_station_ug_stair 15,
rail_station_ug_ticketoffice 21.
Other structures: city_bus 30 (vehicle interior-class), wall_mil_tower 28 and
wall_pri_tower 28 (walkable guard towers), villa_district_gate 19,
road_checkpoint_20 14, mc_garage_ramp 15.

FLAGS / KNOWN LIMITATIONS:
1. Door gaps are cut from actual mesh openings; frame trim narrows them ~0.1-0.2 m
   vs the nominal README spec (e.g. nominal 1.6 m door reads ~1.2-1.4 m clear).
2. Files marked "hard-clamped" in their note were reduced to budget with
   adjacency-only AABB merging. On curved shells (hangars) and arch portals the
   boxes are chunky approximations - Akari's builder is eyeballing these.
3. highway_tunnel_portal: flush road apron (5-7 cm) intentionally has NO box.
   metro_tunnel_portal keeps its raised track-bed lip (0.20-0.88 m, real mesh).
4. concourse-v4 vs stationug-v2 duplicate UG shop modules (different md5):
   only the stationug-v2 set is generated.
5. hills/hangars/tower: full vs _trim variants get separate files (_trim suffix).
