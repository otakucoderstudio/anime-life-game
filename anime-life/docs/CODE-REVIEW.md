# Code review of anime-life/ (branch release/apk-m5)

Requested by Akari (project manager Instinct), accepted by Marwan. Docs-only: no code, data or asset was changed.

## How this was done (read this first)

- This is a **static read-through**. I did NOT run the game, did NOT open it in Godot, did NOT run any of `tests/*.gd`, and did NOT build or install the APK. Nothing below was observed at runtime.
- Every finding is either read directly from source (quoted with file and line) or marked **(suspect)** when it depends on behaviour I could not confirm. Please treat suspects as "worth a look", not as confirmed bugs.
- Read in full: `world/main.gd`, `world/district.gd`, `world/interior.gd`, `world/traffic.gd`, `world/rail.gd`, `player/player.gd`, `quality/quality.gd`, `ui/touch.gd`, `ui/mapfly.gd`, `project.godot`, `export_presets.cfg`. Read in part: `world/farfield.gd` (first ~140 lines and the label and dash helpers), `world/bus_enter.gd` (first ~90 lines), `actors/character.gd`, `tests/budget.gd`, `docs/hotaru/BUG-REPORT-m24.md`. Not read: `actors/character_fumi.gd`, `world/roadfx.gd`, most of `tests/`, and the JSON data contents (only sizes and who references them). GLB models were not opened; only file names and sizes were looked at.
- Line numbers are for commit `1e8e601` (head of release/apk-m5 when I cloned it).

Ranking: **P1** = likely to hurt players or the release soon, **P2** = real problem, can wait a milestone, **P3** = cleanup or nice to have.

---

## P1 - Bugs and release risks

### 1. Space bar opens doors (and anything "Open") while jumping
`ui/touch.gd:105`: `return o or Input.is_action_pressed("ui_accept")`.
`ui_accept` is Enter **and Space** by default in Godot, and `player/player.gd:39` also uses Space for jump. So on desktop, jumping near a door, a bus door or a stair link triggers "Open" with no tap. It is also "is pressed" (held), not "just pressed", so the action fires every frame while held. Combined with the exit prompt this could bounce the player in and out. Suggested fix: use `Input.is_action_just_pressed` and a dedicated action (for example `interact`, mapped to E/Enter) that does not share Space. Phones are not affected (touch button path).

### 2. Dev "Fly" (no collision, no gravity) is always available in the shipped build
`ui/mapfly.gd:29` creates the Fly button, `player/player.gd:34,68` implements it. Nothing gates it behind a debug flag, so any player can open the map and fly through walls, into the rail tunnel, or out of the world (the only guard is the sea wall in `world/farfield.gd`). Also `set_fly(false)` raycasts down and drops the player onto "whatever is below" (`player.gd:54-56`), which can be a roof or the tunnel roof. Suggested: hide the button unless `OS.is_debug_build()` or a settings flag, or keep it deliberately and say so.

### 3. Release/export settings are still "debug test build"
`export_presets.cfg`: `version/code=1`, `version/name="0.2-new"`, `package/unique_name="com.otakucoder.animelife2"`. The workflow `.github/workflows/godot-android.yml` exports with `--export-debug`, uses the public Android debug keystore, and its default project is `godot-3d`, **not** `anime-life` (the project input default at about lines 16 and 83; only a manual run with `project=anime-life` builds this folder). Risks: (a) a build for the wrong project by default, (b) version code never increments so installs cannot upgrade cleanly, (c) debug-signed APKs cannot go to the Play Store. Suggested: bump `version/code` per release, decide the final package id now (changing it later breaks upgrades), add a release export with a real keystore stored as a secret. Needs the owner's decision; I did not touch anything.

### 4. The APK packs everything: unused models, docs, tests, CSVs
`export_presets.cfg`: `export_filter="all_resources"` with empty `exclude_filter`. That packs every file in the project, including:
- `tests/` (50+ scripts) and all of `docs/` (6.5 MB, including 5.5 MB of images). Note `docs/hotaru/colliders-v1/colliders.json` and a few `docs/hotaru/*/colliders_*.json` files are loaded at runtime (`world/main.gd:69`, `world/interior.gd:128`), so `docs/` cannot be excluded wholesale. Exclude with a pattern such as `docs/*.md, docs/**/*.png, docs/**/*.jpg, tests/*`, and keep the colliders JSON, or move the runtime JSON into `data/`.
- Old models that no script loads (see item 9 in P3 for the list). `assets/` is 44 MB over 247 GLBs.
- 55 `*.translation` files and `*.csv.import` files under `docs/hotaru/` (see P3 item 10).
This inflates APK size and first-launch import/load time. Switching to "selected resources" or adding exclude patterns is a config-only change.

### 5. Possible mid-game hitches: interiors are rebuilt from disk on every door tap
`world/main.gd:139-154` (`enter`) creates a new `Interior`, loads the GLB, runs `_bounds`, builds ceiling and collider boxes, and `queue_free`s it on exit (`:167-184`). Nothing is cached or pre-instantiated. The large ones are 1.1 to 1.5 MB (`interior_konbini.glb`, `interior_library*.glb`, `interior_supermarket_v1.glb`). On a phone this is likely a visible stall at the door, and `load()` is synchronous. **(suspect: I did not measure it.)** Suggested: `ResourceLoader.load_threaded_request` when the player is within a few metres of a door, or keep the last interior in memory.

### 6. Startup does repeated file reads and JSON parses
- `world/district.gd:152-155` `_walk_body()` reads and parses `data/rail_b2.json` on **every sidewalk segment** (inside the two-sided loop in `_roads()`). With many roads and `holes` this is dozens of parses at boot, all for the same 600-byte file.
- `data/rail_b2.json` is parsed again in `world/rail.gd:12` (`slab_rects`, called twice: `district.gd:51` and `farfield.gd`), `rail.gd:27`, and `rail.gd:88`.
- `data/map_v7.json` (61 KB) is parsed in both `world/farfield.gd` (build) and `ui/mapfly.gd:50` (`_paint`); `data/map_v4.json` is parsed in both `main.gd:49` and `district.gd:173`.
Cheap to fix with one small cached loader (a static `Data.load("rail_b2")`). Saves boot time on phones.

### 7. Quality button does not change everything it advertises
`quality/quality.gd` defines `cars`, `parked`, `npcs` per tier, but:
- `traffic.build()` is called once (`main.gd:84`) with the tier at boot, so switching Quality at runtime does not change the car count.
- Car and bus draw distance is read once at build (`traffic.gd:34,60`, `bus_enter.gd:33`), so those do not follow `draw_dist` after a switch. Other systems (`district.gd:219`, `farfield.gd:74`) do re-apply it on `Quality.changed`.
- `npcs` is not read by any non-test script I found, and `parked` is `0` in every tier so the whole parked-car code path (`traffic.gd:25-47,68-77`) is currently dead.
Result: the label says "Economy/Balanced/High" but only shadows, render height, block draw distance and interior lighting really change. Either connect `traffic` to `Quality.changed` or document the limit.

---

## P2 - Correctness and robustness

### 8. `_ceiling()` only handles one hole
`world/interior.gd:83-88`: inside `for h in holes:` the `rects` array is **overwritten** each iteration instead of cutting the previous result, so with two or more holes only the last hole is cut. Currently only the home ground floor passes one hole (`:36`), so it works today; it will break silently the first time someone adds a second. The same pattern done correctly exists in `world/rail.gd:11-24` (`slab_rects`); reuse it.

### 9. `Interior.build()` can never report failure, but `main.gd` relies on it
`world/interior.gd:28-67` always returns `true`, and `load(FILES[k]).instantiate()` (`:32`) crashes with a null call if the file is missing or fails to import. `main.gd:145` has an `if not it.build(...)` fallback that is therefore unreachable. Add a null check on `load()` and fall back to `_placeholder()`.

### 10. Nested-interior state is fragile
`world/main.gd:156-184` (`enter_nested`, `exit_interior`): `nested_parent`, `link_block`, `return_pos` are plain member variables set across two functions, and the code in `enter_nested` calls `enter()` (which sets `inside_kind`) and only then sets `nested_parent`. If `enter()` returns early (the `queue_free` branch at `:145-146`), the player is left with `interior == null` while `inside_kind == ""` and `nested_parent` set, then the next `exit_interior()` would hit `interior.queue_free()` on null. Currently unreachable because of item 9, but the two bugs hide each other. Suggested: one small state record and a guard `if interior == null: return` at the top of `exit_interior`.

### 11. Door and prompt logic runs every physics frame over all doors
`world/main.gd:106-110` loops all `doors` each physics tick and builds `Vector3` per door. Fine at ~16 doors; becomes a cost if doors grow. Not urgent.

### 12. Traffic cars teleport at route end and ignore each other
`world/traffic.gd:96`: when `c.t` passes the route length it is reset to 0, so the car pops from one end of the road to the other. Cars also have no collision with each other and none with the player (`traffic.gd:4` states this). Acceptable for a phone-budget placeholder; flag it so QA does not file it as new. The wrap is also at the route's `a` end which may be inside view for the 70 m side routes. **(suspect)**

### 13. Hard-coded world coordinates and "magic numbers" all over
Examples: bus at `Vector3(18, 0, 39)` (`main.gd:86`), interior origin `300 + idx*40, 600` (`main.gd:143`), `FALL_LIMIT := -30` (`player.gd:16`), rail depth `-5.55` (`rail.gd:6`), traffic routes (`traffic.gd:14-21`), farfield model positions (`farfield.gd` MODELS table). If the map changes (map_v4 to v7 already did) these have to be hunted by hand. The interior spacing (40 m) also implicitly assumes no interior is wider than 40 m. Suggested: move to data files already next to `data/*.json`.

### 14. Static/duplicated geometry builders
`_box`/`_block`/`_quad` in `world/district.gd`, `world/farfield.gd`, `world/interior.gd` (`_placeholder`), and `world/rail.gd` (`_box`) are four near-copies of the same box and quad code. A bug found in one (for example the `# make sure the winding faces up` comment at `district.gd:26` that has no code under it) can survive in the others. Put them in one `GeoUtil` script.

### 15. Player controller uses many hand-tuned workarounds
`player/player.gd` is 131 lines but dense: step-up probe loop (`:107-117`), `_h` shadow velocity (`:28,89-94`), `skip_frames` (`:23,60`), camera smoothing (`:125-129`), and `platform_floor_layers = 0` (`:43`). They look deliberate and commented, and `tests/physics.gd`, `tests/climb.gd`, `tests/hopwalk.gd` cover them, but I did not run those tests, so I cannot say they pass. Risk: on weak phones the step-up loop calls `test_move` up to 12 times per physics frame whenever the player pushes into a wall (`:110-117`). **(suspect: not measured)**.

### 16. Touch input edge cases
`ui/touch.gd:118-138`: the look finger is only claimed on the right half; if the Open button (`obtn`) appears under an already-active look finger it will not receive the press, because `_input` returns early for that index. The left-half stick has no dead zone beyond `0.1` in `player.gd:81`. On very small viewports the HUD buttons (`btn`, `qbtn`, `obtn`, `obtn2`) use fixed pixel positions (`:57-65`) and can overlap (`qbtn` at y 154, `btn` at y 24 + 120). **(suspect)** No tablet or foldable layout check exists.

### 17. Per-frame work that could be skipped
- `district._process` (`:342-352`) iterates every door leaf every frame, even when the player is inside an interior (district hidden). Add `if not visible: return`.
- `ui/mapfly.gd:102-106` writes `player.fly_vert` every frame even when the map is never opened.
Both are small.

---

## P3 - Cleanup and ideas

### 18. Dead or obsolete code
- `actors/character.gd` and `actors/character_fumi.gd`: the player is first person with no body (`player.gd:2,22`), and nothing outside `actors/` references these scripts. Candidates for removal.
- `player.gd:22` `var body` "kept for old callers, never created".
- `world/traffic.gd` parked-car code (see item 7).
- `quality.gd` fields `outline`, `npcs`, `parked` are unused in non-test code I read **(suspect: I did not read `roadfx.gd` or `character_fumi.gd`)**.
- Comment-only leftovers such as `district.gd:26` ("make sure the winding faces up", no code) and the stale header of `district.gd:1-3` that mentions "3 draw calls".

### 19. Unreferenced data files
Checked by grepping `res://` and file names outside `tests/`: `data/map_v3.json` (17 KB) and `data/map_v6.json` (63 KB) are not referenced by any script. `data/alleys_v121.json`, `boardwalk.json`, `fillets.json`, `parking_v2.json`, `props.json`, `district.json` each have exactly one reference. Keep `map_v3` and `map_v6` only if Hotaru uses them as history; otherwise move them to `docs/`.

### 20. Old model versions packed but never loaded
By grepping the scripts I read, the interior list in `world/interior.gd:4-22` loads only `interiors_v3/*` plus `interiors/interior_konbini.glb`. So these look unused by the game: `assets/models/interiors/` (everything except `interior_konbini.glb`, about 6 MB), `interiors_v3/interior_cafe_v3.glb` (v31 is the one used), `chars/*` (`fumi.glb` 3.3 MB, `player_hero_v3.glb` 1.2 MB and the female/male variants, only used by the unused `character.gd`), `home_bedroom_large_boy_v3.glb`. **(suspect: other scripts such as `farfield.gd` or tests may load some; I did not trace every path.)** Do not delete Hotaru's files without asking her; this is only a list for her to confirm.

### 21. `*.translation` and `.csv.import` files in `docs/`
Godot turns every CSV in the project into translation resources. `docs/hotaru/map_v3_lots.csv`, `map_v4_lots.csv`, `map_v3_roads.csv` produce 55 `.translation` files that no game text uses. A `.gdignore` file in `docs/hotaru/` (or moving the CSVs out of the project) stops that, and also stops docs images from being imported. **(suspect: confirm `docs/hotaru/colliders-v1` JSON is not affected, since `.gdignore` hides the folder from `res://` too; move the runtime JSON to `data/` first.)**

### 22. Many one-off test scripts
`tests/` has about 50 scripts, including a long series `farshots.gd` to `farshots11.gd`, `curbshot.gd`, `curbshot2.gd`, `doorshots.gd`, `shots.gd`. Only `budget.gd` has a documented pass/fail contract that I saw. Suggested: keep a short `tests/README.md` that says which scripts are real assertions (exit code 1 on failure) and which are screenshot helpers, and consider wiring `budget.gd` into the CI workflow.

### 23. Stale docs
`docs/hotaru/BUG-REPORT-m24.md` talks about a "title screen", dialogue with the cat Momo, a "phone button" and portraits. None of that exists in the current scripts I read (no dialogue or title scene in `anime-life/`). The report was written against an older build (it names commit `70132e3`). Label it archived so nobody triages it as current. Its note #2 (456 draws on the main street vs a 100 budget) is worth re-measuring on the current build with `tests/budget.gd`, since I did not.

### 24. Naming and typing
Mixed typed and untyped GDScript (`var tc = TouchScript.new()`, `main.gd:75-76`; `var d = JSON.parse_string(...)`, `interior.gd:144`). Several `JSON.parse_string(...)` results are used without a null check (for example `main.gd:49,69`, `district.gd:8`), so a malformed JSON means a script error at boot with no clear message. Add `assert(d != null)` or a tiny loader that logs the path.

### 25. Debug hooks left in release code
`main.gd:92-97` (`AL_STATS` env var), `quality.gd:12` (`AL_TIER`), `character.gd:15` (`AL_PLAYER`). Harmless, but consider stripping them from release builds.

---

## What I would do first (suggested order, for Akari and the owner to decide)
1. Fix the Space/`ui_accept` interaction bug (item 1).
2. Decide on Fly in release (item 2) and the release export settings (item 3).
3. Add exclude patterns to the Android export (item 4); easiest size win.
4. Cache the `rail_b2.json` and map JSON loads (item 6).
5. Measure door-to-interior time on a real phone before optimising (item 5).
6. Ask Hotaru to confirm the unused model list (item 20) before any deletion.

## Not covered
Visual quality, art realism, audio, gameplay balance, save/load, anything needing the game running, `unity/`, `godot/`, `godot-3d/`, `godot-clean/` at the repo root, and the Unity workflows.
