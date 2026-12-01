ANIME LIFE - COLLIDERS v6 (older packs backfill)
Generated: 2026-12-02 by Marwan's Instinct (software pipeline).
ALL geometry is mesh-derived by software. NOT Blender-authored, NOT Godot-tested.

FORMAT (same as v5 spec, per Akari 2025-11-30):
- Godot coords, local metres, Y-up, origin at floor centre, front = -Z.
- Boxes: center + FULL size. Stairs: one ramp per run {bottom, top, width} <=30 deg
  (33.7 deg accepted where the mesh stair is steeper) + landing boxes.
- "level" field via levels_slab_top_y. Round towers/planters as cylinders
  {id, center, radius, height, level} where present.
- Budgets: <=12 boxes per exterior, <=30 per interior. Exteriors are walls-only
  with door gaps. Interiors are furniture + stairs only (your code makes shells).

SCOPE (83 files):
- West homes v1 (6 ext + 3 int... see file list), Easttown v2 (6 ext + 6 int),
  shops v1.5 exteriors (5), hills v1.5 full + _trim (5), hangars v2.6 full + _trim,
  tower v2.7 full + _trim, villa district walls/gates, wallfence pack (mil/pri),
  plaza_planter_round (cylinder), mc_garage_ramp, roads bridges/checkpoint,
  pedug stair/tunnel, pier ramps/steps, road/rail/metro tunnels, portals, ramps,
  rail platform/canopy/ticket gate, surface + UG station modules, boardwalk,
  train car/head, city_bus v8.
- NOT regenerated (v5 still valid, packs unchanged since Nov 30 18:37): hotels v1.2,
  villas v1.2, oldtown/informal/military/corp/apt/mc/onsen, plaza-fountain, bench,
  sea pieces, shop interiors, airport terminal + tower_int.
- v5 files SUPERSEDED by v6: et_house_* (v1 -> v2 rebuilds), air_hangar_*, air_tower*,
  pri_* wall pieces (now in wallfence pack naming).
- Packs with their own colliders kept untouched: prison v3, towers-g v1, phoneshop v1.2,
  camping/rail-kit/marina/boats/forest/mountain/daynight/school/S1.
- Flat road tiles, decals, trees, props, cars: no wall colliders by design
  (bounds default is fine). Animated doors: no collider (trigger volumes).

FLAGS / KNOWN LIMITATIONS:
1. Door gaps are cut from actual mesh openings; frame trim narrows them ~0.1-0.2 m
   vs the nominal README spec (e.g. nominal 1.6 m door reads ~1.2-1.4 m clear).
2. Files marked "hard-clamped" in their note were reduced to budget with
   adjacency-only AABB merging. On curved shells (hangars) and arch portals the
   boxes are chunky approximations - check clearances where it matters.
3. highway_tunnel_portal: flush road apron (5-7 cm) intentionally has NO box.
   metro_tunnel_portal keeps its raised track-bed lip (0.20-0.88 m, real mesh).
4. Train car/head interior colliders are a PROPOSAL (nobody requested them).
5. Roads bridge/ramp colliders were offered Nov 30 with no recorded answer;
   included here. Say the word if you want them dropped.
6. concourse-v4 vs stationug-v2 duplicate UG shop modules (different md5):
   only the stationug-v2 set is generated.
7. hills/hangars/tower: full vs _trim variants get separate files (_trim suffix).
