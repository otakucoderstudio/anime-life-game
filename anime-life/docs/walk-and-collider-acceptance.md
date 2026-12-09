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

Three runs on 2026-12-09, each stating its own count:

* H1 v27 `4699eba1` against `et_house_1_int.json`: 339 checks, 0 failures.
* H2 `c4df8a83` against `et_house_2_int.json`: 339 checks, 0 failures, on a one-primitive mesh.
* H1 v40 `dcdd7d84` against the same v27-bound json: fails, correctly. Six primitives and 1531 triangles against a file
  that declares five and 1332, every `*_measured_on` block naming another mesh, and 170 of 323 probe rows not
  reproducing. That is the shape of "this file was measured on other bytes", not of a mesh defect.

The wrong-base control on the two clean runs: base 0 gives 0 failing rows, base 1 gives 120 on H1 and 150 on H2.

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
