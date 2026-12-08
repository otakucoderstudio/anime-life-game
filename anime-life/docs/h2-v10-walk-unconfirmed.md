# H2 v10 walk result: unconfirmed

**Status: unconfirmed, not wrong.** Recorded against commit 58a1c7a, discovered 2026-12-08. Nothing was re-walked and
nothing was rewritten; the commit message stands as written and this note is the condition on it.

## What was claimed

Commit 58a1c7a (2026-12-07), "world: install the v10 interior pair the walk passed on", says the v10 pair for houses 1
and 2 was the exact bytes the twelve-waypoint walk and the three-run stability set were measured on.

## What is solid

The walk's own mesh stamp is `et_house_2_int.glb` 44dc35ee, 96,516 B, 1,377 triangles, which is the shipped mesh and is
what the tree holds today. The walk was performed on the right geometry.

## What cannot be verified

The collider it was checked against. Our copy of the v10 collider, `03-et_house_2_int_v10-01cd6a70.json`, has a
`walk_harness` that names `et_house_2_int_v9.glb`, a file that does not exist, at 95,104 B and 1,355 triangles; its 14
tread probes say they were reproved on `et_house_2_int_v10.glb`, which is a third build again; and it declares no
`triangle_index_base`, so its triangle ids have no declared origin.

So the stop heights the walk compared against cannot be tied to the mesh that was walked. That is the whole of the
defect: the room is not in question, the bookkeeping is.

## Open question before anyone re-walks

Hotaru's account of the same file has its probes naming a build of 96,376 B and 1,375 triangles; our copy names 95,104 B
and 1,355 in the harness. Same field, different numbers. Either two v10 colliders circulate or one reading is wrong. Her
sha for the file she means settles it, and until then H2 stays as it is.
