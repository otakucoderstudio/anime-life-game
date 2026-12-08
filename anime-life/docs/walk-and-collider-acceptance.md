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
