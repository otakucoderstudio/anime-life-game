# Code map

Where things live in `godot-3d/main.gd` (the whole game is currently one script).

Line numbers move; the anchor function in each row is the stable way to find a section (search for `func <anchor>`).

| Section | Anchor | Lines (today) | What it owns |
| --- | --- | --- | --- |
| Materials and mesh plumbing | `mat()` | 37-78 | Toon/outline material cache, chunked mesh batching (45 m chunks), `mesh`/`box` factories, batch flush. |
| Boot, fonts and theme | `_ready()` | 79-121 | Loading layer, font fallback (Arabic), theme scale, scene entry. |
| Signage and wires | `tag()` | 122-138 | `Label3D` signs, cable/wire curves used along the street. |
| Prop GLB pipeline | `pmat()` | 139-156 | Loads `props/*.glb` once, keeps a shared mesh cache, batches prop instances into the street. |
| Street layout | `strip()` | 157-255 | Road strips, gaps, `world_row` blocks, park, `build_world` (the whole grid). |
| Street furniture | `pole()` | 256-337 | Poles, bikes, vending machines, shops, planters, Tokyo Tower, the station block. |
| Building kits and facades | `izk()` | 338-547 | `code_facade` (the code-built buildings), window rows, roofs, occupancy rectangles (`occ`), GLB building kits. |
| Street assembly | `build_street()` | 548-607 | The street: buildings, props, wires, `build_world()`, `occ_audit()`, `build_collisions()`. |
| Trees and characters | `sakura()` | 608-831 | Sakura trees, character rigs (code-made and VRM), `build_player()`. |
| NPCs | `add_npc()` | 832-1213 | Street NPCs, room NPCs, their wander/visibility/interaction logic. |
| Save and load | `save_game()` | 1214-1239 | Save dictionary, `user://` file, restore on launch. |
| Doors and transitions | `make_doors()` | 1240-1267 | Door markers, fade transitions, `door_check` proximity trigger. |
| Frame update | `_process()` | 1268-1359 | Per-frame: doors, station tick, clock/date, HUD, bench rest, subtitles. |
| Light physics | `phys_ground()` | 1360-1418 | Custom cheap prop physics (solids, kickables) for weak phones. |
| Room walls and bounds | `reg_walls()` | 1419-1671 | Room wall rectangles, `push_walls`, `clamp_walk`, `build_collisions` (character collision bodies). |
| Phone UI | `build_phone()` | 1672-1983 | Phone shell, apps, map, camera, AI, glyphs. |
| Rooms, station and districts | `B()` | 1984-2306 | `build_room` dispatch, station platform and train, room prop sets, `enter_room`/`exit_room`, and every district builder. |
| Quests, stats, inventory, shop | `qadd()` | 2307-2702 | Quest log, stats screen, wardrobe, relations, gifts, inventory, shop, graphics settings. |
| World map and district UI | `world_refresh()` | 2703-3378 | City map, districts map, navigation, `street_dressing`/`street_details`. |

## How the game builds

1. `_ready()` builds the UI layers and calls `build_street()`.
2. `build_street()` lays out the playable street, then `build_world()` adds the surrounding city grid, then `occ_audit()` reports overlapping footprints and `build_collisions()` gives the player solid ground and walls.
3. Rooms are built lazily: `enter_room(kind)` calls `build_room(kind)`, which places that room far away at `Vector3(300 + idx*40, 0, 0)` and remembers the origin in `room_org`. Rooms share the same scene tree, so `exit_room()` simply teleports the player back to `street_ret`.
4. The phone is a separate `CanvasLayer`; each app is rebuilt on open.

## Where to add things

| You want to add | Touch |
| --- | --- |
| A new building look | `building()` / `code_facade()` and the `cols` palette in `build_street()` |
| A new street prop | a GLB in `props/` and a `pglb("name", ...)` call |
| A new enterable room | a case in `build_room()`, bounds and spawn in `enter_room()`, contents in `room_extras()`, a door in `make_doors()` |
| A new district | `build_<name>()`, the dispatch in `build_room()`, the `ZONE_KINDS` list, and a map entry in `build_districts()` |
| A new phone app | the app list in `build_phone()` plus its `open_*` function |
| A new interaction point | a `room_pts` entry (rooms) or a `doors` entry (street) |
| A train destination | `TRAIN_LINE` next to `build_station()` |

## Verifying changes without a phone

- Parse/behaviour: `godot --headless --path godot-3d --quit-after 90` and read the log. `SCRIPT ERROR`, `Parse Error` and `Identifier ... not declared` are failures.
- Startup counters: `OCC lots=<n> overlaps=0` and `COLL bodies=<n> lots=<n>`.
- Frames: `godot --path godot-3d -- shot <hook>` saves `/tmp/shot1.png` at frame 60. Hooks include `street`, `world`, `station`, `ride`, `ui_street`, `phone`, `districts`. On a headless server wrap it in `xvfb-run` with `LIBGL_ALWAYS_SOFTWARE=1`.
- New textures or GLBs need one `--headless --import` pass before any run sees them.
- The APK is built by `.github/workflows/godot-android.yml`; nothing here can be phone-tested locally.

## Known structural debt

- `main.gd` is ~3,400 lines and holds world building, UI, save and input together. The plan is to move subsystems out one at a time (`core/util.gd` was the first), verifying with a headless run plus a frame after each move.
- District buildings come from `models/kobo` and `models/izk` GLB files that are gitignored, so they are absent in a clean checkout and the districts open empty. Those models belong in a downloadable asset pack, not the APK.

