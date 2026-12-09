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
  interior door.
* The interior meshes carry no triangle at all in the door plane band at any height 0.50..2.35: no jamb, no leaf, no
  threshold. The doorway's only collision is the shell, and there is nothing in it to open.
* No triangle sits at x 2.9167 in any interior mesh. 2.9167 is the shell's inner face, which is the face the corridor's
  0.97525 is measured to.
* The head at 2.2000 is above 1.7779, the highest ceiling a walk can catch on a 0.26 floor, so the head is a triangle
  measurement and never a walk result.

Coordinates are in the mesh frame; the house transform yaws the mesh so the door faces the street.

A case from 2026-12-09, because it is the one that nearly cost a gate: the H2 v21 collider whose filename ends
`-15ecbf8f` hashes `d1c9a5ba`, and the v21 that gates clean in the same folder ends `-2d3949bd` and hashes `0c3ecc3c`.
Two files, two hashes, neither suffix matching its own content. A filename can never be used to identify a file.
