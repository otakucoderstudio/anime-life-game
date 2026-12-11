# Walk results and collider ids are separate artefacts

A walk result is valid against a mesh hash. It is not invalidated by a collider re-issue, and a collider re-issue does
not cost us a re-walk.

Why: the walk is a property of the geometry the player's capsule stands on. The walk harness places every stop from
coordinates it reads out of the collider file (tread tops, nosing z, landing ends) and compares the feet against a
height. No stop is ever placed from a triangle id. A triangle id is bookkeeping that says which face a row is talking
about, and it has its own correctness, checked separately by `tools/collider_check.py`.

So the two are recorded and reported apart:

* A walk is reported with the mesh sha256 and the triangle count it ran against, plus the collider file's hash for the
  expected heights. It stands until the mesh changes.
* A collider is reported with its own sha256 and the four-check result (id exists in the named mesh, +y facing within
  15 degrees, probe x and z inside the named triangle in plan within 1 mm, plane height at the probe equal to the
  expected y within 2 mm), with failures per row and their coordinates.
* A stale id is a bookkeeping defect: it does not move a tread, and it does not invalidate a walk against the same mesh.
  It does invalidate any future check that uses those ids as evidence, so it is reported to her as a re-issue.

Every file she sends is archived in `docs/hotaru/file-ledger.md` with its hash the day it arrives, superseded files
included. A superseded file is the only positive control we get for a check meant to catch what was wrong with it.

## A bake that changes nothing is a failure, not a pass

On H1 v21 the first bake was written to `assets/models/easttown/et_house_1_int.ao` while the world reads
`assets/models/easttown/interiors/et_house_1_int.ao`. The world said "AO STALE, neutral fill", neutral fill turned out to
be a no-op, and the baked frame came out byte-identical to the unbaked one: 0 differing pixels of 921,600.

Zero difference is the alarm, not the result. Every bake acceptance reads the frame difference against the unbaked frame
first, and a difference of zero fails the bake before anything else is looked at. The same applies to any change whose
whole point is that pixels move.

## A mesh that takes baked occlusion must read it as occlusion

A mesh whose material consumes vertex colour as albedo must not receive baked occlusion through that same channel, or
the bake silently rewrites its colour. `world/interior.gd` builds Contacts (line 402), Junctions (442) and the floor
grain (541) with `vertex_color_use_as_albedo = true`, and the bake writes AO into COLOR_0 on every mesh it bakes, so on
a baked frame those overlays are painted with the occlusion value. The unbaked frame has no COLOR_0 and reads 1.0,
which is why the defect only appears after a bake.

## Lighting: the paired-frame distribution

Every lighting change is judged against an unbaked reference frame of the same camera, and the numbers go in the PR body.
Shoot a pair in one session, never across sessions. Over the room crop, in linear light, per channel:

- **median** of after/reference. The invariant: unoccluded surfaces sit at 1.000 in all three channels. A median away
  from 1.000 means the light model is wrong by that factor, and the factor is the correction to apply.
- **p10**, the dark tail. This is where occlusion and shaping show up.
- **clamped fraction**: share of pixels within 2 sRGB of an albedo-only pass. This is the ceiling. A high number means
  the ceiling is hiding the model's real response; it says nothing about colour.
- **floor fraction**: share of pixels within 2 sRGB of albedo x 0.40. Same reading for the bottom end.

Measured on H1 v21, camera fixed, 132,105 sampled pixels: before the ceiling lift the median was 1.000/1.000/1.000 with
84.0 percent clamped, which was the clamp, not the model. With the ceiling lifted the median came out 1.261/1.067/1.000,
so the light was 26 percent hot in red and 7 percent in green. Correcting the three light colours by that ratio in linear
light brought the median to 1.015/1.000/1.000, the clamped fraction to 5.9 percent, p10 to 0.278/0.341/0.346 and the room
mean luma from 94.70 to 106.79 against a reference of 110.83.

## Hashes: a filename suffix is never a content hash

The hex suffix on a transferred file's name is a label from the side that transferred it. It is not the sha256 of the
bytes. Every check hashes the file it actually opened and prints that hash; nothing reads a hash out of a filename, and
a mismatch between the two is not a finding about anyone's files.

## Closure: the solid under a named surface

A walk row names a surface. Nothing asserts that the solid under it has six faces, which is how a landing whose top was
named and whose near wall was never modelled passed every check we had. `tools/closure_check.py` closes that gap: for
each tread, landing and arrival row it bounds the geometry under the row's footprint and censuses the six faces of that
bound, counting a face only when triangles lie on the plane and their normals point out of it. Rows that come back open
are listed with the plane and the size of the gap.

H1 v21 (15fa1544), measured on the mesh: walk1, the landing at x 0.95..2.75 y 0.26..1.82 z -1.20..-0.30, is missing its
near face at z -0.30 over the whole face. walk2_t7, the top tread of the upper flight, is missing its back face at
z 1.80. walk0_t1 is missing its underside, which sits at the floor. walk3 is a four-triangle patch, not a block.

H2 v10 (44dc35ee), the same rows: walk1 is missing only its underside, so the near face at z -0.30 is present there.
The missing wall is a regression between H2 and H1, not a pattern across the houses.

## A doorway is a hole in the shell, and its band is the jambs minus the capsule radius

Measured on the shipped meshes at both wall faces (z -2.4140 and z -2.2670), heights 0.50 to 2.35. Interior meshes:
H1 4699eba1, H2 c4df8a83, H5 9bd81fda.

| house | shell glb | west jamb | east jamb | opening | head | capsule band | centre |
| --- | --- | --- | --- | --- | --- | --- | --- |
| H1 | `et_house_1_sand_shed` | 1.0610 | 1.9010 | 0.8400 | 2.2000 | 1.3289..1.6331 | 1.4810 |
| H2 | `et_house_2_brick_dormer` | 1.0606 | 1.9284 | 0.8678 | 2.2000 | 1.3285..1.6605 | 1.4945 |
| H5 | `et_house_5_tall_rust` | 1.0606 | 1.9284 | 0.8678 | 2.2000 | 1.3285..1.6605 | 1.4945 |

Band is jamb plus/minus 0.267857, the player capsule radius (`player.gd:108`). That gives a 0.3043 wide band on H1 and
0.3321 on H2 and H5. The two shell families differ on the east jamb only, 1.9010 against 1.9284, so H2 and H5 pass
0.0274 wider on that side.

* The west jambs differ by 0.0004 between the families, 1.0610 on the sand shed and 1.0606 on the brick dormer and tall
  rust. That is the mesh, not a rounding slip. Do not tidy it to one number.
* The jambs are square through the 0.1469 wall: both faces give the same two edges to 0.0000.
* A third pair, 1.0606..1.9005, exists at z -2.4380 in both families. It is the outer plinth band, inset 0.4 mm from
  the wall face, and it is not a second door. It was carried for a while as an "interior door pair"; there is no
  interior door. The wall's own outer face is z -2.4137, which makes the wall 0.1469 thick; the -2.4380 plane is a
  separate 0.7 m band, y 0.2000..0.9000, of 8 triangles over 3.6306 m2 sitting 0.0245 in front of the wall. No wall
  thickness is quoted off the plinth.
* The interior meshes carry no triangle at all in the door plane band at any height 0.50..2.35: no jamb, no leaf, no
  threshold. The doorway's only collision is the shell, and there is nothing in it to open.
* No triangle sits at x 2.9167 in any interior mesh. 2.9167 is the shell's inner face, which is the face the corridor's
  0.97525 is measured to.
* The head at 2.2000 is above 1.7779, the highest ceiling a walk can catch on a 0.26 floor, so the head is a triangle
  measurement and never a walk result.

Coordinates are in the mesh frame; the house transform yaws the mesh so the door faces the street.

**The entrance move was approved at 08:49:04 and withdrawn at 11:09, and the door stays where it is.** The move would
have taken H1, H2 and H5 to a 0.84 m opening at x -2.22..-1.38, centre -1.80, and sealed the old opening x 1.06..1.90
flush on both faces. It was withdrawn because the obstruction it was meant to solve is leftover geometry, not the
room's design. The face at z -1.2560 that stops every eye-height ray is prim 2's own index buffer, ids 112 to 121, ten triangles of
one five-face shell left behind when the switchback landing's floor was removed: 112 and 113 the end plate at x 2.7500
with geometric normal +x, 114 and 115 the plate at x 0.9500 with -x, 116 and 117 the top at y 2.9200 with +y, 118 and
119 the underside at y 1.8200 with -y, and 120 and 121 the vertical face at z -1.2560 with -z. There is nothing at +z,
so the shell is open toward the room. All ten sit inside x 0.9500..2.7500, y 1.8200..2.9200, z -1.2560..-1.2000.
Deleting them takes v42 from 1479 to 1469 triangles, prim 2 from 548 to 538, and shifts every id above 121 down by 10.
All ten go; the earlier reading that ids 114 to 117 were perimeter edges came from printing the file's whole triangle
array at indices 108..126, which sits inside prim 0 and is not prim 2 at all.

The ray settles it. From the current opening at x 1.20, 1.48 and 1.70 with the eye at 1.86 the ray hits id 120 at
z -1.2560, t 1.0108. Drop ids 112 to 121 from the intersection set and the same ray returns no hit at all, clear
through the room; at y 0.90 and 1.40 there is no hit either way. So the entry standard reads: the opening at
x 1.0606..1.9005 gives 2.660 of clear height once the panel is deleted, against 1.560 with it in place, and 1.560 is
0.22 under the 1.7801 character, which is why the head passes through it. Delete the six triangles and the current
opening meets the standard.

Nothing else follows from the withdrawal. No front-wall cut in any house, no sealed old opening, no shell change, no
spawn re-derivation: the route, the spawn rule and the entry standard all keep the current opening.

Two approvals that went with the switchback do not survive it and are not carried forward: the 1.64 underside on H1's
and H2's landing, and the getabako under it. There is no 1.64 face anywhere in v42. Both are re-stated against the
straight stair once what is under the new arrival landing has been seen.

`world/farfield.gd:774` is the one place the door's position is written in code: `ET_DOOR_X := {0: 1.540, 1: 1.540,
3: 0.000, 4: 1.545}`. It drives the sliding leaf's stamp, the door trigger, the return point and the spawn formula, so
it is the constant that changes with the door. `world/interior.gd:1098` carries the alignment in a comment (house 1:
opening x 1.0606..2.0248, genkan x 1.0124..2.0730, centre 1.5427) and that comment's east jamb is 0.1238 wider than
the 1.9010 the shipped sand shed measures, so the comment is already stale against the bytes.

## A walk on a patched collider is not a gate

H1's interior v40 `dcdd7d84` (278792 B, 1531 triangles, 6 primitives) was walked with shell `719ed7ad` (124384 B,
1206 triangles) on 2026-12-09, both files loaded together at identity. It is a rig result and it is recorded as one.

The shipped `data/east_town_v293/et_house_1_int.json` is bound to the v27 mesh `4699eba1` (1332 triangles): its 77 box
rows and 18 walk_surfaces rows describe the old switchback, and one of its guard panels stops the capsule at z
-1.4861. So the walk ran on a patched copy of that json, and the patch is part of the result:

* `level_openings` replaced with one row, x -2.84435..0.90565, z 1.494..2.462 at y 3.38. That is the well cut in
  `719ed7ad`'s plate, whose edges are x -3.037 / -2.84435 / 0.90565 / 3.037 and z -2.463 / 1.494 / 2.406 / 3.51.
* `boxes` emptied.
* `walk_surfaces` emptied.

On that rig the capsule walks 10 of 12 legs, door to upper floor: max y 3.3904, no stall and no fall, and it stops on
her bed at (-1.1281, 3.3737, -1.7164) against the bed's south face at z -1.7772, y 3.73..3.93, which is furniture and
not the stair.

Three numbers from the same run, all from the surface the capsule stands on:

* Guard handrail top 4.324, standing surface 3.380, so 0.944 above the floor the player stands on, and 1.139 above
the landing at 3.185. Nothing between 3.38 and 4.324 is open along the opening's perimeter. The 1.064 figure that
circulated earlier needs a 3.26 standing surface and does not apply to anything a player stands on.
* The newel, a 0.056 square post at x -2.31835..-2.26235, z 2.40600..2.46200, makes no gap on the arrival path. The
widest south clear span between balusters on the 0.2627 pitch is 0.2067 against the 0.5358 capsule, and the arrival
leaves through the north run with 0.6941 clear between x -2.52540 and -1.83130.
* The open band at the end face, z 2.406..2.462 by 0.056 at x -2.84435, is not visible from the landing. Rays from the
landing at z 2.434 stop on the generated floor slab's east face at x -2.8444 (y 3.22, 3.31) and on her guard end post
at x -2.7884 (box x -2.84440..-2.78840, z 2.40600..2.46200, y 3.380..4.380), and a ray from the eye on the landing
meets her own corner at (-2.8244, 3.3867, 2.4060). The shell plate is solid over that band at both levels.

The v40 walk does not carry to v42 either: 52 slab triangles changed between the two, the ceiling the capsule passes
through on the way up among them, so the climb is re-run on the mesh that ships.

**None of it is a gate, and none of it may be quoted as one.** The gate needs a collider file built against the mesh it
walks: interior v42 with its own `level_openings` and its own `boxes`, plus shell `719ed7ad`. Until that file exists,
house 1 has no gate, whatever the rig above says.

That file now exists. v45 with collider v49 is H1's gate, in its own section at the end of this document; this rig
result stays recorded as a rig result and is superseded as H1's record by that gate.

## Winding is a collision property, not a look

`world/interior.gd` gives every interior MeshInstance3D `create_trimesh_collision()` at 1086-1095 and every shell
MeshInstance3D the same at 1113-1114. That call leaves `backface_collision` at its default false, so each triangle
collides from the side its winding faces and from no other. An up-wound underside is therefore a face that is not there
from underneath, and a down-wound top is a face the capsule falls through.

That is why a stored normal agreeing with the file is not a check, and why the sign test on the geometry is. Measured
on the bytes, the horizontal faces near the slab plates:

| shell | 3.140 | 3.260 | 6.140 / 6.200 | 6.260 |
| --- | --- | --- | --- | --- |
| H1 `a46d38d1`, `719ed7ad` | 8 down | 8 up | 8 up at 6.200, with 6.247 and 6.350 down | 8 up |
| H2 `210f61d5` | 8 up, none down | 8 up | 8 up at 6.200, with 6.247 and 6.350 down | - |
| H5 `1d05d83b` | 6 up, none down | 6 up | 8 up at 6.140, none down | 8 up |

The winding test that counts is the sign of the geometric normal against the surface's job: an underside faces down,
a walking surface faces up, a rail's underside faces down. A file's own report that every normal agrees with its stored
normal at a minimum dot of 0.999999999999998 is each normal compared against itself, and it cannot fail; it is not
winding evidence and it is not counted here. A pair of files named `cull` that is byte-identical to its double-sided
twin is a pair of camera frames, not a culling test.

The project honours `doubleSided` false, twice, and the file is `world/interior.gd`: `_cull_back_shell` at 1062,
called at 61 on the room the moment it is loaded, duplicates the material of every surface whose `cull_mode` is not
`CULL_BACK` and sets it to `CULL_BACK`. `assets/models/easttown/interiors/et_house_1_int.glb.import` carries no
material or cull parameter, so the importer's own reading of the glTF flag is what arrives and then the code enforces
it again. A down-wound rail top in v42 was therefore not drawn from above at all: the 38 reversed faces fixed the look
as well as the collision, because a face that collides from one side only is also a face that draws from one side
only.

So house 2's level-1 ceiling and house 5's level-1 and level-2 ceilings are wound the wrong way: three horizontal
sheets that render as floors from below because the shader is cull_disabled, and that no capsule can stand on or be
stopped by from underneath. That is a collision defect at each level, not a shading note. House 1's 3.140 sheet is
correct at 8 down and its top ceiling has both facings.

A case from 2026-12-09, because it is the one that nearly cost a gate: the H2 v21 collider whose filename ends
`-15ecbf8f` hashes `d1c9a5ba`, and the v21 that gates clean in the same folder ends `-2d3949bd` and hashes `0c3ecc3c`.
Two files, two hashes, neither suffix matching its own content. A filename can never be used to identify a file.

## The gate reads the mesh's structure out of the file

`tools/collider_gate.py` gates a collider file against the mesh it names. It reads the primitive count, each
primitive's triangle count and the triangle-id band that primitive owns out of the GLB and prints them, so a mesh with
six primitives is gated as six primitives. That is not a detail: v40 puts 442 triangles in prim 5 behind its own
POSITION accessor, ids 1089..1530 of 1531, and a harness that walks five primitives cannot reach them at all, so every
probe on them fails for a reason that is not in the mesh.

It recasts every probe row on the bytes: the id exists, the named triangle covers the probe's x and z in plan, the
triangle's plane at that x and z is the row's value, and the face points the way the row needs it to. It does not
believe the declared `triangle_index_base`: the whole recast runs at base 0 and at base 1, and the wrong base has to
fail on rows. It prints its own check count at the end, counted at run time. The file's `gate_result` describes
whoever wrote that file, and no number from it is carried into our run.

It also reads the declared `geometry_sha256` in either of the forms the files use, and when the value is the list form
it checks the structure the list declares: the primitive count, each primitive's POSITION and index byte pair, and the
file size, every one of them recomputable from the file. And it finds a bare `measured_on` block, not only prefixed
ones; without that, a provenance check silently does not run, which is worse than one that fails.

Runs on 2026-12-09, each stating its own count:

* H1 v27 `4699eba1` against `et_house_1_int.json`: 340 checks, 1 failure, and the failure is the provenance block
  naming mesh sha `784d35fd` where the file is named for `4699eba1`. Recorded as known and not chased: the geometry
  hash matches, so the probe rows hold for the geometry, and the declared identity differs.
* H2 `c4df8a83` against `et_house_2_int.json`: 340 checks, 1 failure, the same shape, `44dc35ee` against `c4df8a83`.
* H1 v40 `dcdd7d84` against the same v27-bound json: fails, correctly. Six primitives and 1531 triangles against a file
  that declares five and 1332, every `*_measured_on` block naming another mesh, and the probe families not
  reproducing. That is the shape of "this file was measured on other bytes", not of a mesh defect.
* H1 v45 `9abd231a` against collider v49 `127b2031`: 281 checks, 0 failures, recorded in its own section below.

The wrong-base control on the two v27-family runs: base 0 gives 0 failing probe rows, base 1 gives 120 on H1 and 150
on H2.

The headroom rows state a rule in their own notes: the 0.05600-deep bands on the stairwell boundary are skipped,
because a guard rail's cap 0.944 above the floor is a barrier and not a ceiling. The gate implements that as what a
plate is - a face is skipped when another horizontal face lies at most 0.0600 above it at the same plan point and the
two face opposite ways, and both faces of the pair go together - and it prints every skip with both heights and both
triangle ids, so a reader can see what the rule removed from the answer. A ceiling slab's underside has no such partner
inside that depth (H1's floor plate is 0.12000 thick), so the rule cannot swallow a real ceiling. Two controls: on v45
it skips exactly three bands, 3.7300 and 3.9300 above the door, 3.7300 at the entry and 4.3240..4.3800 at the north
step-off, which is the guard cap the row's own note names; and a headroom row given the skipped face as its expected
value still fails ("first face above y 3.3800 is 5.9200, row says 4.3240", "the first face above is triangle 17, row
names 438"), which is the check that the rule did not make the family vacuous.

## v42, as measured by main on the bytes

`d11f16e8` at 278048 B, 1479 triangles in six primitives at 164 / 151 / 548 / 162 / 12 / 442. These bytes have not
been in my hands, so every number in this section is recorded as main's measurement, not as mine.

* 52 triangles go against v40, not 50: 38 from prim 0, 12 from prim 1, and 2 from prim 2 which are baluster bottoms at
  3.380. By row: 12 at 2.920, 12 at 3.020, 14 at 3.200, 14 at 3.380.
* Prim 5 is not the same triangle set as v40 although both hold 442: ids 440 and 441 moved to z 1.494..2.462, which is
  the end-face widening. The count matching is not the set matching.
* The ceiling at 2.920 now covers 28.3307 m2 against a slab footprint of 31.7509, and the difference, 3.4202, is 3.7497
  by 0.912: the well. The upper floor at 3.380 has one uncovered region, x -2.8440..0.9057 and z 1.4940..2.4060, the
  same 3.420 m2. The shell's plate hole is x -2.84435..0.90565, z 1.494..2.406, so mesh, shell and well agree to 0.4 mm
  in x and exactly in z. Three files on one rectangle is the thing that had been missing all day.
* Winding at the 4.3240 row in prim 2: v40 has 37 down-facing triangles there and v42 has 9, of which 8 were already
  down in v40 (ids 132, 133, 144, 145, 156, 157, 179, 359) and 501 is new. So 29 turned up and 1 turned down, 30
  changes at that row. An earlier count of 36 and an earlier "28 baluster tops" are both withdrawn. Only the horizontal
  row was scanned: a post's side faces can flip without touching it, so her 42 for prim 2 is not in dispute and is
  most likely 30 horizontal plus 12 vertical. Her total stays hers.
* Prim 3: six ids, 102, 103, 114, 115, 126, 127, all at y 0.4300, cushion undersides whose tops at 0.5500 face up in
  both files.
* Her report that 1479 of 1479 normals agree with the stored normals at a minimum dot of 0.999999999999998 is each
  normal compared with itself. It cannot fail and it is not winding evidence.

**v42 is not accepted.** The 56 vertical faces at mean y 3.695, the baluster and rail side faces whose normals run 180
degrees between v40 and v42, cannot be settled statically. On v40's bytes those 56 faces sit inside one welded
component of 192 triangles that does not close, and of the 52 welded components that touch the guard band only 7 are
closed, all 7 wound outward, so there is no adjacency to judge a normal against; the meshes are exported unwelded.
What accepts v42 is the gate's guard probe and nothing else: if the capsule walking at the well is stopped with its y
unchanged, the guard collides and v42 stands; if it walks into the well, v42 fails and the reversed side faces are why.

v42 never shipped. v43 `668379ce` removed the ten panel triangles, v44 `cd1ef51b` reversed the 38 faces, v45 `9abd231a`
negated their stored normals, and v45 with collider v49 `127b2031` passes both the gate and the guard probe, below.

## v45 with v49, 2026-12-09: the gate and the guard probe

Interior v45 `9abd231a` (277040 B, 1469 triangles, six primitives at 164 / 151 / 538 / 162 / 12 / 442) with shell
`719ed7ad` (124384 B) and collider v49 `127b2031` (79427 B). Those three shas are the ones the run printed off the
files it loaded, and the imported scene is bound to them by the import sidecar, whose `source_md5` for the interior
(8debb3e5) and the shell (d666d118) equal the md5 of the delivered bytes.

The gate: 281 checks, 0 failures, in the families tread 60, edge 112, headroom 95, level_openings 3, mesh identity 8,
provenance 1 and base 2. The mesh's declared structure was checked as well as its hash: 6 primitives, the per-primitive
POSITION and index byte pairs (7272/1968, 5868/1812, 19368/6456, 5832/972, 31476/72, 15912/5304) and the 277040 byte
size all match the file, and `geometry_sha256` recomputes to `62cef680c970e37b`.

The walk: 19 of 19 legs, door to upper floor, 17 step-ups, max y 3.3874, final (-2.6414, 3.3874, 0.1360). The route is
derived at run time from the collider's own `clear_path.route.legs`; the spawn (1.4456, 0.31, -1.9481) is proven true.

The guard probe, which is what accepts the pair: from the upper floor toward the well centre (-0.9693, 1.9500) at
y 3.3800 the capsule STOPS at (-1.1755, 3.3839, 1.1617) with y_delta 0.0039 after 285 frames, and the engine's own
slide report names the face it stopped on: collider `et_house_1_int_col`, contact (-1.1733, 4.3409, 1.4379), normal
(0,0,-1). The capsule came to rest 0.008 short of that face, which is the player's own safe margin. The guard collides,
the well is behind it, and v45 with v49 stands.

### Two defects in v49's route, open

The mesh and the probe and box data stand. The route does not, in two places, and the walk above runs only because the
harness substitutes two aims. Both substitutions are temporary, printed in the run log, held outside the repo, and
they touch none of her files.

* The door leg runs x 1.4456 from (1.4456, 0.26, -1.9481) to (1.4456, 0.26, 1.95) and declares `nearest_solid_m` 2.66.
  Her own rail box at x 1.15565..1.40565, y 0.26..4.38, z 1.494..1.550 sits 0.04 m from that line, which a 0.2679
  capsule cannot pass, and the walk stalls at z 1.2197 every time. The leg's clearance does not count her boxes.
  Temporary substitution: aim at (1.78, 0.26, 1.90), east of that box.
* `uf1` ends at (-2.71935, 3.38, 1.70), which is inside the level-1 opening x -2.84435..0.90565 z 1.49400..2.40600, so
  its own aim point is over the hole; the walk stalls at (-2.5746, 3.1921, 1.8538). Temporary substitution: aim at
  (-2.71935, 3.38, 1.30) on the upper floor.

A pass on those substitutions is not a pass on v49 as declared. v50, with the door leg moved east of that box and uf1
off the opening and its clearance recomputed against her boxes, is what the gate and the walk are re-run on unchanged.

### A declared minimum is only as good as its sample grid

v50 moved the door leg east and declares `nearest_solid_m` 0.386189 for it, taken at the sample at z 1.8000, which is
0.250 past the rail box's own z band 1.49400..1.55000. No sample lies inside that band, so the declared minimum is not
the true one. The 0.29435 recorded here earlier is withdrawn: it was 1.7000 - 1.40565, an x-only difference taken at an
aim 0.400 north of the band, which is the same defect as the 0.386189 it was meant to correct. Where the declared line
crosses the band it passes at x 1.6747 and the true passage is 0.26826, 0.00036 over the 0.2679 capsule. The walker's
own frames bend 12 mm east there as the capsule grazes the box, so the walked minimum is 0.27345: v50's door leg was
inside a centimetre of the capsule for the whole crossing, not 26 mm clear. A route's clearance is a property of the path, and
a sample grid reports only the tightest point it happens to sample. Every future collider needs its minima taken from
the true tightest point on the path, with a sample inside every band the path crosses, or the number bounds the
samples and not the passage.

v50 was walked on 2026-12-09 and an earlier note here recorded it as climbing 2 of 19 legs and stopping on the `lf1`
step. That was the harness, not the collider: the door-leg closest-approach print left an `else: break` at the end of
the leg loop, so every run after that edit stopped after the second leg, and v49's 19 of 19 predates the edit, which is
why only the later runs were truncated. With the loop fixed, v50 walks 19 of 19 with the guard probe stopping at
y_delta 0.0037 and v52 walks 19 of 19 with it stopping at 0.0039. The bug stays in this record because the bug is the
finding: a walk that stops early reports the same shape as a walk that is blocked, and only counting the legs the
harness actually ran tells the two apart.

The walk's tolerance is part of its result. A leg counts as passed within 0.18 m horizontally and 0.45 m vertically of
its aim, and 0.45 is more than twice the 0.195 riser, so a leg can pass standing on the tread below the one it aimed
at. On v52 the `gf` leg declares its aim at y 0.2600 and the walker ends at y 0.4057, 0.1457 above it on the first
tread, and the leg reports OK. `lf1` passes in one frame because the walker already stands 0.179 from that aim, inside
the 0.18, so the first step-up is never tested. v52, with a sample inside the rail band and its per-leg minima taken
from the true tightest point, is the file the gate and the walk pass on unchanged.

### v52, accepted on the rig, and three defects in what it declares

v52 (`098a0c4439...`, 112784 B, cut on mesh v45 `9abd231a`, 277040 B) passes the gate 281 checks 0 failures and walks 19
of 19 at a 0.15 m vertical tolerance with every stair leg started from the foot of its own tread; the guard probe stops
at y_delta -0.0000 and the door leg measures 0.33932 at (1.7443, 0.4637, 1.4727) against 0.337847 declared.

Three things in it are declarations that disagree with the geometry they describe. They are recorded next to the
numbers because a route read as accurate is what produced every wrong clearance in this file:

- `gf` declares its aim at y 0.2600 while the floor there is the first tread. The walker ends at y 0.4057, 0.1457 above
  the declared height, and passes only because the 0.15 tolerance is barely wider than that gap. It takes 241 frames
  against 65 in v50, and that hunting is the walker looking for a floor the route says is somewhere else.
- `land` climbs 0.1945 m while typed flat.
- the door leg snaps up 0.1767 m at (1.7251, 0.4441, 1.2650) on a leg the file calls flat.

v52 is not imported. The mesh in the tree is v27 `4699eba1`, 5 primitives and 1332 triangles; v52 is cut against v45
`9abd231a`, 6 primitives and 1469 triangles, and the gate on that pair fails 171 of its 281 checks.

### The entry, measured on v45

The first face above the ground floor at the entry reads 2.9200: 14 down faces over 28.3307 m2, the ground-floor
ceiling. The upper floor at 3.3800 is 16 up faces over 32.6169 m2. The clearance against the 1.7801 character is
2.6600, which is 1.1000 more than the 1.5600 the panel left. The panel's ten triangles are gone: no vertex of the mesh
is strictly inside the guard box x 0.9500..2.7500, y 1.8200..2.9200, z -1.2560..-1.2000, and the five prim-0 triangles
that touch that box all lie flat on y 2.9200, the ceiling plane its top face coincides with.

Rays from inside the opening at z -2.2670 toward +z, cast by this gate: eye 0.30 stops at 3.7670 at x 1.20, 1.48, 1.62
and 1.70, and at 3.7610 on triangle 1090 at x 1.34; eye 1.00 stops at 4.9390 on triangle 368 at x 1.20 and 5.0513 on
triangle 72 at x 1.70, clear at 1.34, 1.48 and 1.62; eye 1.60 is clear at every x but 1.20, where it stops at 3.7610 on
triangle 1102. The 3.7610 is the measured value at that x; an earlier statement that eye 0.30 reads 3.7670 at every x
was a rounding.

### The 38 faces, with the column labelled

v44 reversed 38 faces and v45 negated their stored normals: 114 vertex rows, 21 in prim 2, 6 in prim 3, 87 in prim 5,
none shared with another triangle in its own primitive. On v45's bytes the 38 are 4 at y 4.3800 and 29 at the rail-post
foot plates, up; 3 at y 4.3240 and 2 at y 0.3300, down; 7 in prim 2, 2 in prim 3, 29 in prim 5. Any normal column that
accompanies that list is the v43 value before the reversal, not the shipped one, and has to be labelled as such.

### The geometry hash, and what it does not cover

`geometry_sha256` hashes, per primitive in file order, the POSITION accessor bytes and the index accessor bytes, each
block prefixed with its length. It covers the winding and it does not cover NORMAL. Measured on v45's own bytes:
negating all 21432 NORMAL floats leaves the hash at `62cef680c970e37b`; swapping two index values of triangle 0 moves
it to `423e7d8e22643827`. That is why v43 `6ac1578a` and v44 `62cef680` differ, the winding reversal being in the hash,
and why v44 and v45 share `62cef680`, only NORMAL changing between them. The two rows have to be read together: the
winding was reversed in v44 and the normals negated in v45, and only the pair makes the stored and the geometric
normals agree.

## A slow run was drawing, not stepping

The H2 route walk spent 2026-12-11 dying at the sandbox's execution limit with no result, and the two explanations tried
first were both wrong: that the world brought up more geometry than the route needs, and then that the walk's physics
stepping was the cost. Measured instead of guessed: `tests/_buildtime.gd` puts the world build at 21297 ms and the H2
room build at 4635 ms, 25.9 s together, and the route itself is 506 physics frames. The remaining 90 s was the
rasteriser, drawing those frames through llvmpipe under xvfb at a few frames a second.

`--disable-render-loop` removes it. The renderer stays up, so `create_trimesh_collision` still builds the room's
colliders, and only the drawing stops. The same run then finishes in 4.1 s, and the unpatched release line at
`1b3200d0` walks 282 of 282 in 4.4 s with final (1.3752, 3.3875, 2.1895) and max_y 3.3876. Every route harness in
`tests/` is run this way now.

`--headless` is not the substitute: the dummy renderer leaves the trimesh collision with nothing to build against, the
room arrives with no colliders, and every walk fails. `--fixed-fps 60` is safe to keep: it holds the simulated step at
1/60 while the loop stops waiting on the clock, and a run with it and a run without it reach identical positions - 200
of 282 samples compared, every x, y and z equal to six decimals, on 2026-12-11. What that comparison also showed is that
the harness's own setup waits have to be in simulated time, not in process frames: the same harness waiting on process
frames completed 282 of 282 with `--fixed-fps` and stopped at 200 without it, which is the wait and not the flag.

The lesson generalises past Godot: when a run is too slow to finish, measure the parts before naming the expensive one,
and check whether the cost is in the thing being tested at all. Here it was in the thing drawing the test.

## A green walk says nothing about a floor

On 2026-12-11 the H2 route walk passed 282 of 282 while the floor it walked on stood at 0.2666 against a declared
genkan of 0.160. It passed because each stop is compared to its sample within `TOL_Y` 0.40, and 0.40 cannot see a
0.100 error. The room's SLABCHECK was the only instrument that caught it, and it had been failing all along.

So a walk result is a statement about the path: the capsule can get from the door to the exit, over the things in the
way, within 0.40 vertically. It is not a statement about the height of any surface it stood on, and quoting one as
evidence about a floor is a misreading of the number.

What the error means in the game is not bookkeeping. At H2 the player stands 0.100 above the genkan they can see, at
the door of the house, which is visible in the first five seconds of walking in.

The way to make a walk able to see it: at each sample, compare the body's own y against the surface height the record
declares for that point, at a tolerance tight enough to matter, and print it as its own line with its own count. That
is a floor check the route can carry, and like every check here it needs a positive control - a record carrying a
deliberately wrong surface height, and the log showing the new line naming it - before any of its passes are quoted.
