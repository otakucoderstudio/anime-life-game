# Build notes

Small things that cost someone an hour once.

## Three wrong instruments, zero real faults (30 Dec 2026)

A night spent measuring four East Town doorways ended with no fault found in any of them. The doors slide open
when the player comes within reach, the collider slides with the leaf by the same number (`ET_LEAF_SLIDE`,
`world/farfield.gd`), and the player walks out through the opening. What went wrong was every tool used to look.

**RULE: A MEASUREMENT THAT DESCRIBES SOMETHING ELSE IS MORE EXPENSIVE THAN NO MEASUREMENT.**
It does not look wrong. It looks like a number, it comes with a bounding box, and it sends the work somewhere
real. Three instruments produced one wrong answer each:

- **A selection that matched on one axis.** The leaf lookup matched x only, so it found a leaf 22 m away in z
  and reported "the leaf draws 0 pixels". A selection must refuse when the match is not unique: ask for both
  coordinates, and print the count when it is not exactly one.
- **An old file read as a new result.** A frame from an earlier run was compared against a fresh one, and the
  difference was reported as the effect of a change. If the two frames are not from the same process, there is
  no comparison.
- **A camera derived from the room's centre.** The room is not centred on its door, so the camera landed inside
  a wall and produced an all-black frame whose "0 pixels changed" was read as "nothing draws there". Use the
  position the game itself places the player in.

**AND: AN INSTANCE ORIGIN IS OFTEN A HINGE EDGE, NOT THE OBJECT'S CENTRE.**
The door leaf's instance sits at the opening centre and its mesh spans -0.48..+0.48 around it, so the drawn
centre and the collider are the same point. Reading the instance transform as "where the door is" turned a
0.85 m open slide into a 0.85 m rest offset and produced a fault that did not exist. Read the mesh's own AABB
centre before calling any transform an offset.

## Two rules that cost eight wrong answers in one night (29 Dec 2026)

Every number below came from a real measurement. Each one described something other than what it was read as,
and each one would have sent the work somewhere wrong.

**RULE ONE: A COMPARISON OF TWO FRAMES IS INSIDE ONE PROCESS, OR IT MEANS NOTHING.**
Two runs of the same build, same camera, same frame: **18.72% of pixels differ, 3.5% of them by more than 8
counts, max 66.** The world clock, the player's settling and the interpolation differ between processes. Every
cross-process frame comparison made that night - "3.22% of pixels changed, so the change is visible", "the two
files are byte-identical, so nothing changed", "the gap closed" - was noise dressed as a result. The fix is
cheap: render the before and after frames in the SAME run, hide the object, render again. Two runs, two numbers,
no meaning.

**RULE TWO: ASK WHAT THE NUMBER DESCRIBES BEFORE ASKING HOW BIG IT IS.**
Eight instruments lied in one night, each in the same way - they measured a world slightly different from the
game's:

- a camera that was not the one rendering, so the frame was from another eye;
- a direction taken from a guess instead of the camera's own basis;
- a start point inside the stairs, so the first thing hit was the stairs;
- a ray, which has no width, asked to find a body 0.535 m wide - it slipped through a window and reported a gap
  that did not exist;
- a leaf mesh scaled about its origin, which is not its centre, so it grew from one edge and left the gap it was
  meant to close;
- a probe that matched "the nearest leaf" in a street of 24 leaf groups, and measured a neighbour;
- a ray through a jamb, which meets the wall before the leaf, used to measure the leaf's width;
- a frame that was new, on a new build, byte-identical to the old one - because the object that was changed is
  not the object that renders. Hiding it settled that in one run: the far-field door leaf draws at most 1 count
  of difference, while the shell it hides behind draws 32,282 pixels of the doorway.

The habit that catches all eight: before believing a number, say in one sentence what object it came from and
what that object is in the game. If the sentence needs a guess, the number is not ready.

## `project.godot` shows up modified after an export, and nothing is wrong

Godot rewrites `project.godot` when it runs an export and drops any key whose value equals the engine default - for this project that is `display/window/size/viewport_width=1152`, `viewport_height=648` and `handheld/orientation=0`, all of which are Godot's defaults - so the file comes back shorter after every build with no setting actually lost (the runtime values are identical either way). Keep it out of commits; it is not a real change.

## Release builds

Branch from `release/apk-m5`, export with:

```
godot --path . --export-debug "Android" /path/to/anime-life.apk
```

Debug-signed, uploaded as a pre-release, sent by hand. Record the commit the build came from in the release notes, so the build can be matched to a tree afterwards.

## Correction: four East Town houses are proven, and the proof table proves nothing today (28 Dec 2026)

The entry above says only house 1 is proven, so only kit 0 gets a doorway. **That is wrong**, and it was
written from a grep over data files rather than from the game's own output. Measured on the running city:

**1. Four houses are proven, from their own route samples.** The builder prints one line per house:

    east town interior et_house_1_int: spawn proven from her route sample (1.4456, 0.2600, -1.9481), 0.33 m from the door in plan
    east town interior et_house_2_int: spawn proven from her route sample (1.2500, 0.1600, -1.9075), 0.46 m from the door in plan
    east town interior et_house_4_int: spawn proven from her route sample (0.0000, 0.2600, -1.9481), 0.32 m from the door in plan
    east town interior et_house_5_int: spawn proven from her route sample (1.4456, 0.2600, -1.9481), 0.33 m from the door in plan

So **kits 0, 1, 3 and 4 have a door**. Kits 2 and 5 (`et_house_3_int`, `et_house_6_int`) have no collider
record at all - their JSON files are mesh records - so they have no room and no door.

**2. `ET_SPAWN_PROOF` is entirely expired.** Every recorded collider hash differs from the file on this tree,
and three of the four mesh hashes differ too: house 1 changed/changed, house 2 changed/changed, house 4
changed/changed, house 5 changed/OK. The table is the fallback for a house with **no** door-side route
sample; these four have one, so the expiry costs nothing today - but **the table is not evidence about any
house right now**, and a house without a route sample would be unproven on it.

### What this changes

The doorway code was never the blocker: four houses have apertures. **What stops the player 0.75 to 1.01 m
short of the door centre is something else**, and the probe that measured it has a suspected artefact of its
own - it teleports the player to y 0.10 while the frontage apron's top is 0.35, so the body may start
embedded in the apron. **That has to be fixed before the stop distance is believed.**

**The lesson, again and worse:** a grep over data files was taken as a statement about runtime behaviour.
The builder prints the answer every run; the cheap move was to read its own lines.

## Merging without git's own safety: the checks are yours

We merge by hand - `git commit-tree <tree> -p main -p <branch>` and a push to `refs/heads/main` - because the
tooling has no merge action. **That skips every check git would otherwise run, and it takes the branch's tree
WHOLE.** A branch cut from an older `main` therefore does not conflict: it simply does not contain whatever
landed since, and the merge **deletes it silently.** Main keeps building, the entry disappears, and nobody
finds out until someone goes looking weeks later. That is worse than a broken build, because it loses work
without breaking anything.

On 27 Dec this nearly happened: a docs branch was cut from `7b38600`, `#667` landed as `55e5e66`, and the
merge would have taken the tree back to a state without `#667`'s entry. It was caught before the push.

**Three rules, every time:**

1. **Before the merge, print the merge base and compare it with the current `origin/main`.** If they differ,
   rebuild the branch on top of `main`. No exceptions - not for docs, not for one line.
2. **After the merge, compare main's file list before and after.** Not "is the new thing there" - **"is the
   old thing still there"**. `git ls-tree -r --name-only <old> > /tmp/before` and the same for `<new>`, then
   `diff`; a path that exists only in `before` is a silent deletion.
3. **`commit-tree` bypasses git's guarantees, so every guarantee is now yours.** If an ordinary merge or a
   rebase plus fast-forward does the same thing, use it - the hand-built commit is for the case the tooling
   forces, not the default.

**A check is owed here.** Nothing in the repo would catch a silent deletion today. The cheapest useful guard
is a pre-push comparison of the tree before and after (rule 2, scripted), because it is generic: it catches a
deleted image, a deleted test, or a deleted entry. A narrower guard - a test that asserts a list of
BUILD-NOTES entry headings still exists - catches only what someone remembered to list, and that list is
exactly what gets forgotten. If only one is built, build the tree comparison.

## A release is trusted when its commit is on the merged branch

Every release notes the commit it was exported from. That alone is not proof: before a build is sent, show that the commit is on the merged branch.

```
git diff <built-commit> origin/release/apk-m5
```

Empty output means the tree that was built and the tree that is merged are the same, so the APK corresponds to code anyone can point at. Non-empty output means the build came from something that never landed - rebuild from the merged branch instead of sending it.

## Our preview is colour-honest, and here is the measurement

Before trusting a look judgement ("the floor reads warm", "the sofa is too saturated") we need to know the render path does not shift colour. It does not. Seven flat unshaded swatches placed in the house room, rendered through the game's own environment at 1280x720, sampled at their centres in the output PNG:

| swatch | source | measured | delta |
| --- | --- | --- | --- |
| white | 255,255,255 | 255,255,255 | 0,0,0 |
| grey | 128,128,128 | 128,128,128 | 0,0,0 |
| sofa #6B8286 | 107,130,134 | 107,130,134 | 0,0,0 |
| red | 204,31,31 | 204,28,28 | 0,-3,-3 |
| green | 38,153,51 | 37,153,50 | -1,0,-1 |
| blue | 31,64,191 | 28,64,191 | -3,0,0 |
| black | 5,5,5 | 0,0,0 | -5,-5,-5 |

Environment at the time: `tonemap_mode` 0 (linear), `tonemap_exposure` 1.000, `tonemap_white` 1.000, glow off, adjustments off. Every swatch comes back within 3 counts, and the only misses are the darkest channels, which is 8-bit rounding at the bottom of the range. There is no tone curve in the path: what goes in comes out. A shift seen in a frame is the light, not the renderer.

The same swatches under the room's own light, for the difference between renderer and room: white 224,208,187; grey 128,117,103; sofa 128,140,125; red 255,47,39 (clipped); green 54,163,51; blue 38,61,154; black 17,14,10. That is the room light's colour - warm (1.00, 0.90, 0.76) at 1.15 energy over a 0.55 ambient - so white goes warm, blue loses 37 counts and black lifts off zero.

## A saturated red under the room light clips, so say so

Red 204,31,31 renders as 255,47,39: the red channel is clipped. Any judgement about a saturated red surface in an interior is being made on a colour the renderer could not show, and the note that goes with the frame should say so. Same for anything else that reaches 255 on a channel.

Test: `tests/etcolour.gd`, which prints the environment and both passes.

## Speckle on a slope or an edge-on wall: check shadow bias before hunting for a second surface

A stipple that appears on a raked face, or on a wall seen at a grazing angle, is usually shadow bias rather than two surfaces fighting. (Hotaru's rule, and the one to try first.)

It is worth knowing both cases, because the fix is different and one of them looks like the other:

- **Two surfaces at the same depth** - a decal drawn in the wall's own plane, for instance. The speckle follows the seam, stays put as the light moves, and disappears the moment the decal is offset a few millimetres along the surface normal. That was our junction bands: pushed 6 mm into the room, the static went away.
- **Shadow bias** - the speckle moves when the light or the camera moves, appears on slopes and grazing angles, and is fixed by bias settings on the light, not by moving geometry.

If offsetting the surface does nothing, stop looking for a duplicate and look at the light.

## A frame from a `-s` harness, and the one thing that stops it working

When a question is about what the camera sees, the cheapest instrument is a `SceneTree` script run directly
(`godot --headless --path anime-life -s tests/_yourharness.gd`) that instantiates the real scene, points a
`SubViewport` camera at a spot, and saves a PNG to `/tmp`. Nine lines, no test framework:

```gdscript
extends SceneTree
func _cap(eye: Vector3, dir: Vector3, tag: String) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(480, 270)
	sv.own_world_3d = false
	sv.world_3d = root.get_world_3d()   # NOT get_world_3d(): a SceneTree is not a Viewport
	root.add_child(sv)                   # NOT add_child(): children hang off the tree's root Window
	var cam := Camera3D.new(); cam.fov = 70.0; cam.near = 0.05; cam.far = 600.0
	sv.add_child(cam); cam.global_position = eye; cam.look_at(eye + dir * 10.0, Vector3.UP)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i: int in 4: await process_frame
	sv.get_texture().get_image().save_png("/tmp/%s.png" % tag)
	sv.queue_free()

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	# ...place the camera, call _cap(), then quit(0)
```

**The one thing that stops it:** `extends SceneTree` means `self` is the tree, not a node. `get_world_3d()` and
`add_child()` do not exist on it, and Godot reports that as a *parse* error, so the file never loads at all — it does
not fail at run time where you would notice. Use `root`, which is the tree's `Window` (a `Viewport`). A harness written
with `self` compiles nowhere and stays dead until someone runs it.

**Two smaller things.** `sv.own_world_3d = false` makes the capture use the live world rather than an empty one, which
is the point of a street-level frame. And the scene needs real frames to settle before the first capture — 100 frames
is what this project's own harnesses use; fewer gives you a frame of the world still being built.

**A harness that has never run is not a harness.** This section replaced `tests/_winview2.gd`, which was committed with
exactly the mistake above, could not parse, and was referenced by nothing for its whole life. If a `-s` harness is
written for one question and that question is answered, delete it and keep the recipe here.

## The tree that renders is the tree that has been imported

A fresh `git archive` of the repo is not a runnable world. Godot renders only what it has imported, and an import that
half-finishes renders *less* than a dirty working tree does — the scene loads, the props appear, and the ground and the
buildings are simply not there. Two hours went into frames of an empty blue world that were, in fact, frames of a tree
whose imports had not finished.

The checks, in the order they are worth doing:
- `--headless --import` until it exits on its own; killed halfway it leaves `.md5` records without artifacts, and the
  next pass skips those files because the record says they are done.
- A `.import` sidecar without its artifact in `.godot/imported` is the fingerprint: delete the `.md5` and re-import, or
  copy the artifact across from a tree that already has it (same source hash, same artifact).
- Before using a frame, count the render's own errors: `Cannot open file` and `No loader found` mean the picture is
  missing pieces, not that the lighting changed.

## Shoot the game the way the player sees it, from the state the player is in

A capture harness that builds its own camera can photograph a world the game has switched off. The player spawns
*inside a house*, and while inside, `main.gd` hides the district and renders the room — so an outdoor camera pointed at
the street renders sky, with no error and no warning. Call `exit_interior()` first, wait for the world to come back, and
then place the camera. If a frame looks empty, check the game's own state before doubting the geometry.

## A docs-only change merges on a verified diff, not on a check

The pull-request workflows trigger on `anime-life/world/**`, `assets/models/**`, `docs/hotaru/**`, `data/**`,
`tests/_interiorbuild.gd` and the workflow files themselves. A change under `anime-life/docs/` matches none of them, so
GitHub starts no workflow and the PR carries **no check at all** - it can never be green. Waiting for green on a docs PR
is a deadlock, and the tempting fix is the wrong one: bolting `docs/**` onto the GDScript parse filter runs a parse
over markdown and reports success about nothing, which launders the absence of a check rather than replacing it.

So a docs-only PR is gated on its diff instead. Before merging, `git diff --name-only <base> <head>` must contain
nothing but `.md` files under `anime-life/docs/`. A single `.gd`, `.tscn`, asset, workflow file or `data/*.json` in
that list means stop and report. This is an exception with a reason, not a lower bar: it exists because the check that
would cover this change does not exist, and it is only valid while the diff is genuinely documentation.

## The shadow toggle inverts when ambient is present - measure with ambient at zero

With the light's shadows switched OFF the frame gets **darker**, not lighter, on the street at 16:30: 139.4 mean with
shadows on against 115.7 with them off, reproducible in either order and stable across repeated frames, across 71% of
the pixels. It is not this project - a minimal scene with a plane, a box, one `DirectionalLight3D` and a flat-colour
ambient reproduces it (169.96 against 148.25).

**But the condition matters, and it is the difference between a warning and a dead end: the inversion only happens when
ambient is present.** With the ambient at zero the same toggle behaves correctly - at 16:30 the sun-only frame is 70.66
with shadows and 78.43 without, so the shadow removes 7.76, which is 9.9% of the sun-only frame.

So the rule is not "shadows cannot be measured". It is:

- measure shadows with the ambient at zero, where the polarity is correct;
- state the ambient you measured under, because the same numbers mean something else with it in;
- never quote a depth taken by flipping the flag with the ambient on - every such number in this project is void,
  including the 6.6% and 11.6% quoted on 18 December;
- and when a toggle produces a result that cannot be physical, suspect the toggle before the scene.

## A capture harness that cannot tell you it is stale is not a harness

Two ways a harness writes a frame that looks like a result and is not, both hit on 24 December:

**Pinning the state can pin the thing you are trying to change.** Setting `main.set_process(false)` to stop the game
overwriting the sun and ambient also stops the day/night update, because the cycle is driven from main - so the sky and
fog freeze at whatever hour was last written, and the frame is captured at the wrong hour while carrying the right sun.
Set the hour, let main run, and pin only the parts that fight you (shadow flags, pedestrian motion).

**Assert before the shutter.** A capture must check that the sky band it is about to save matches the cycle's own
background colour for that hour, and fail loudly instead of writing the frame. Compare against what the cycle says, not
against what looks plausible: on 24 December a run produced six frames whose sky was the 18:00 colour at 12:00 and
16:30, and the difference was large enough to be read as the effect being measured.

The settle is part of the measurement: 40 frames per hour with the cycle running, then the capture, then a check.

## Closed question: the district on the toon ramp (24 December)

Attempted, rejected, and closed with its method attached so a future attempt starts from the arithmetic.

**Census** of the District node at `f9f0acf`: 121 meshes - 1 ground with its own noise shader, 3 flat-colour
per-vertex, 57 with a material override using vertex colours and per-vertex shading, 51 with per-surface materials
using vertex colours and per-pixel shading, 9 with none. The visible facades are the last two groups.

**What happens if you convert them.** 111 surfaces put on `world/toon.gd`: facade crop 117 -> 206 at 12:00, 121 -> 201
at 16:30, 92 -> 145 at 18:00. The facades roughly double and the street reads washed out, not cel-shaded.

**Why, in arithmetic.** The ramp is `band = ndl > 0.42 ? 1.0 : (ndl > -0.02 ? band_mid : band_low)`. A facade at 30
degrees to the sun takes band 1.0 - full light - where Lambert gave it about 0.5. Every surface within about 65 degrees
of the sun is lit flat out, and the exposure is tuned for Lambert. It is not double counting: the same ramp rebuilt
without `render_mode diffuse_toon` produces identical frames.

**What a real attempt needs.** Band values that preserve the exposure - something near 0.85 / 0.60 / 0.40 rather than
1.0 / 0.86 / 0.70 - derived from the ndl distribution of the district's surfaces against Lambert, not chosen by eye in
one camera. Also: exclude the missing-asset proxy materials, or a missing asset stops looking like a missing asset, and
note that the ramp is `specular_disabled`, so `roughness = 1.0` is doing work the ramp will not do.

## A comment describing intended behaviour, next to a line that does not implement it, survives review indefinitely

The tower door's travel had a comment above it claiming ".996 on the base towers, 0.971 on the s0975 ones" while the
line computed .930 and .919, and the shipped doors left 54 to 68 mm of the opening covered for as long as anyone can
trace. Nobody caught it because the comment was the review: a reader who trusts it has no reason to check the
arithmetic under it, and a reader who checks the arithmetic sees a plausible expression, not a contradiction.

The defence is narrow and it works: **when you touch a line, read the comment above it and check the two agree.** Not
when you write the comment - when you touch the line. That is the moment the mismatch is cheap to find, and the only
moment anybody is looking at both.

## An instrument that answers about something other than the thing (26 Dec 2026)

Two entries, one pattern, because recording the individual corrections without the pattern will not stop the next one.

**The swing was first computed against the leaf's bounding box, which reported 1.65 degrees, and that was wrong in the
direction that would have stopped the work.** `door_leaf_834_axis_origin.glb` is 0.8340 x 1.9370 with a z envelope of
-0.0450..0.0380, and at its hinge edge (x = 0) its own vertices occupy z -0.0450..0.0000 only. A box built from the
envelope has thickness at the hinge that the panel does not have, and a box that thick against a 3.4 mm jamb gap clips
within two degrees. Swept as its own 36 triangles the same leaf clears 90 degrees and first touches at 93.40. The box
was answering about a solid the asset never contained.

**And the frames, the same day.** Two readers looked at the same two frames of the installed door and both described the
leaf as lying on the wall beside the opening, with the doorway clear behind it. The span measurement said the leaf's world
x span was 301.0640..301.8980 against the hole's 301.0609..301.9009 - three millimetres at the hinge, three at the latch,
no yaw, no offset. The dark region both of them read as a clear doorway was the panel's shadowed face. A rendered frame is
evidence, but reading one is not a measurement, and two people agreeing on a reading is not two measurements.

**The same class as the vertex count, the `ready` flag and the AABB minimum.** A count of vertices is not coverage, a
flag that says ready is not a room that loads, and a box's minimum is not the geometry's edge. In each case the
instrument returned a number about its own model of the thing, and the number was believed because it was precise.

**The strip's clamp, for the record, since four days went into it.** `world/interior_ao.gdshader:74` clamps `s` to zero
and that clamp IS on the strip's path: above y 3.38 `s` is negative, `q` collapses to the fragment's own position, and
a service strip on `et_house_1_sand_shed.glb` (sha256 `719ed7ad…`, 124,384 B) whose inner face sits 5.26 cm outside the
well's x_max of 2.750 reads well_mask 0.19 against 0.00 on the wall beside it. The strip is the mask's soft fringe on
the well's edge. It is not a bake, not AO, and not the key's occlusion. An earlier reading in this record held that the
clamp was a no-op on that wall because the wall sits below the well plane; that reading was not measured and it is
wrong - the fragments are at y 3.58..5.93, above the plane. Two readings were corrected by measurement on the way to
this one, and both are kept here rather than tidied away.

## Pushing from the build sandbox: the route is ssh, not https (26 Dec 2026)

Operational, because a reset hits this wall again and the answer should be in the repo rather than in a conversation.

`origin` is `https://github.com/otakucoderstudio/anime-life-game.git` and **https has no credential**: no
`~/.git-credentials`, no credential helper, no token in the remote URL, so `git push` fails with
`could not read Username for 'https://github.com'`. The working route is the authorised ssh key at
`~/.ssh/id_ed25519`, and `ssh -T git@github.com` authenticates as `otakucoderstudio/anime-life-game`.

Push by naming the ssh remote explicitly rather than rewriting `origin`:

    git push git@github.com:otakucoderstudio/anime-life-game.git <branch>

Read the ref back with `git ls-remote` before reporting a push, and never force-push main.

## Importing a new asset in this sandbox: it cannot be done here (26 Dec 2026)

`--headless --import` hangs before its first scan line - the log holds the version banner and nothing else, and it
was given 60, 65, 80 and 100 seconds with the process table cleared first. `--headless --editor --quit` exits 0 in
seven seconds with `WARNING: Scan thread aborted` (`editor_file_system.cpp:1434`) and writes no `.import` and no
cache entry. Backgrounding it does not help: detached child processes are terminated when the bash call returns, so
a launch-and-poll across calls is not available either.

Every other Godot invocation works - the harness runs that produce frames, tables and spec dumps all load the
project and render. It is `--import` specifically.

**So every new asset in this project needs its `.import` and its `.godot/imported` entry produced somewhere that is
not this sandbox** - the export pipeline or a machine with the editor - and committed, before a sandbox run can load
it. `.import` files are tracked in this repo (fifteen of them under `assets/models/easttown` alone), so that is the
established route, not an invention.

This explains a whole class of "asset did not load" that otherwise reads as a broken file. The workaround that
verified the door mechanic was to test against `h1_door_leaf_wide.glb`, which is already imported in the working
tree - and that workaround has its own caveat, recorded here: the wide leaf's local AABB starts at z = 0 while the
selected `5ccd785b` straddles its pivot (z -0.045..+0.038), so the two are not interchangeable pixel-for-pixel in
z and the swap needs its own frames.

## H4's door: a design note confirmed by geometry, and the value of mine that broke it

`interior.gd` has carried a note from H1's leaf since the door mechanic landed: the pivot is the panel's own inner
face and not the wall mid-plane, because Design measured that the other pivots contact the frame before 90 degrees.
Nobody had tested that on a second house. It is tested now, on H4, by sweeping the leaf's own envelope against that
room's own shell triangles (919 of them, 80 on `leaf_front`, 95 within 1.35 m of the pivot), box-vs-triangle SAT,
one degree at a time, with everything else held fixed:

| pivot z | what it is | first contact |
| --- | --- | --- |
| -2.2155 | the leaf's mid-thickness | 26 deg, against the wall's inner face at z -2.1945 |
| -2.1945 | the wall's inner face | 90 deg |
| -2.1780 | the leaf's own +z face | clear through 90 |
| -2.2530 | the leaf's -z face | 16 deg |

So the note was right, and it is now a measurement on two houses rather than a sentence repeated. **The value that
broke was mine**: -2.2155 came from me in the previous run as "the leaf's mid-thickness", which is a plausible
reading of the bounds and not a design figure. The pivot is -2.1780.

Two instrument faults had to be repaired before any of those numbers meant anything, and both are worth remembering
because both produced confident output while measuring nothing:

1. **SAT with two corners.** Projecting only the box's two opposite corners onto each axis leaves out the extreme
   point for any axis that is not axis-aligned, so the interval comes out too wide and every triangle reports as a
   hit. The negative control - a triangle 2.5 m away - came back HIT. With all eight corners projected the control
   passes both ways: a triangle inside the leaf box HITs, one 2.5 m away MISSes. **The sweep that broke my pivot
   value was the first one whose controls passed.**
2. **A capsule cast from inside the room.** The first blocker test walked a capsule down the room's centre and
   reported "blocked" on its very first sample in both the shut and the open state, because it was hitting the
   room's own collider. A test that always reports blocked and one that always reports clear are the same object.
   Casting a ray from the doorway outward is the only version that measures the door: **shut, the ray meets
   `DoorBlocker` at z -2.1405; open, it meets nothing.**

And one frame fault: the first pair of frames carried the HUD label `et_house_1_int` because the main scene's camera
kept the viewport. They were frames of another house. The fix is to stop the main scene's processing and assert the
active camera is the probe's own; the frames that ship with this change print `MINE` and the door in them carries the
twelve-triangle metal handle that only H4's own leaf has.

**A leaf adopted from a room must be reparented after the door is in the tree.** Reparenting with keep-global while
the door node is still outside the tree reads its transform as identity, so the leaf keeps a world pose that is then
offset by the hinge a second time. Measured: a 0.0750 m thick panel landing 2.2 m behind its own blocker. The closed
pose now reads, from the node in the built room, x -0.5000..0.5000, y 0.2650..2.1900, z -2.2531..-2.1780, against a
hole of -0.5100..0.5100 and a head of 2.2000: 10 mm of reveal each side and 10 mm of clearance.

## The switch has to darken the room in the shader, and a frame that frames the wrong thing proves nothing

`interior_ao.gdshader` is `render_mode ... unshaded`. Its output is the whole picture, so the OmniLight3Ds the switch
was turning off were being read by nothing: two lamps at energy 0.75 went to zero and the walls, the floor and the
ceiling did not move. A reframed on/off pair differed by **mean 0.04 with 0.0 percent of samples over 2** - and that
looked exactly like a feature that does not work.

It was a camera. The first framing looked at the switch plate and caught only the window's daylight pool; the second
framed the room but not the two decals the switch does change. **An instrument that frames the wrong part of the scene
can report a true zero about a feature that works**, and the number is more dangerous than a wrong one because it looks
like evidence.

What the switch now does: on off it multiplies the room's own surfaces through a `room_dark` uniform in the interior
shader, 1.0 -> 0.35, set on every `ShaderMaterial` in the room whose shader is `interior_ao`. The street photograph and
the window sky are other materials, so they keep their daylight - which is the point, since the day outside does not end
because a lamp went off indoors. Measured on one camera, lights on and off:

| region | on | off | delta |
| --- | --- | --- | --- |
| sky-coloured pixels (the window and the sky, selected by blue above red rather than by brightness) | 175.6 | 175.6 | **0.00** |
| everything else in the frame | 112.7 | 39.4 | **-73.3** |

The selection is by colour and not by brightness on purpose: the brightest pixels in the frame are the room's own lit
wall, which is exactly what the switch is supposed to change. An earlier pass that took the brightest 5 percent
reported 234.9 to 106.8 and would have read as "the window went dark too" - it had measured the wall.

0.35 is picked by looking at a frame, not by arithmetic: the room reads as a dim room with its furniture, the stair and
its railing still legible, not as a black box. The fixture face and the ceiling pool keep the behaviour they already
had.

**The plate still has no toggle.** It is one `BoxMesh` 0.09 x 0.13 x 0.02 with no children, and its only state change is
its own albedo dropping from 0.92/0.91/0.88 to 0.55/0.54/0.52 - which is invisible in a room that has just gone dark.
That is an asset, and Design has it.

## A projection says the subject is on screen; it does not say you can see it (26 Dec 2026)

Six wide shots of the same room came back showing the inside of a wardrobe. The camera position was computed, then the
plate was projected with `Camera3D.unproject_position`, and the projected point landed inside the frame every time - so
each attempt was taken as framed and each attempt was wrong. `unproject_position` answers one question, "does this point
fall inside the camera frustum", and it answers it the same way for a point behind the tall wardrobe against the room's
right-hand wall as for a point in the open. It has no opinion about what stands between the camera and the point.

The fix is not a better projection. It is a second instrument: before saving the frame, cast a ray from the eye to the
subject and require that the first thing it hits is the subject. A frame is only worth saving when the projection says
on screen AND the occlusion ray says unobstructed. Either check alone passes on the case that fails.

The same run produced the mirror image of the error in the switch frames: a camera aimed at the plate that caught only
the window's daylight pool, and a camera aimed at the room that missed the plate. Both were "pointed at the subject" by
projection. What settled it was standing where the player stands - the pair now in the record is shot from room-local
(0.60, 1.55, -1.10), 2.12 m from the plate, aimed at it, and the plate measures 24 px tall in a 1280x720 frame at
fov 60. That number is the honest limit of that frame: it shows the room's light changing, and it cannot show which way
the lever points.

## A ray fired from inside a collider reports nothing, and a single-sided sheet reads as a touch (26 Dec 2026)

A delivered room carried no collider of its own - a body could only hit the three procedural wall boxes placed at the
layout's hx/hz, which are not where the mesh's walls are. Proving the new collision needed two instruments, and both
have a failure mode that reads as a pass.

**Rays cast from inside the room are worthless.** A ray that starts inside a collider is not reported as a hit, so a
fan fired from the room's centre toward its walls can return "nothing there" for a room that is solid all round. The
fan that went into the record is cast outward from the doorway: ten rays across the room, nine hit `small_shop_col` at
z 1497.500, and the tenth - the door axis at x 0.0 - passes through the opening and lands on the far wall at 1502.420.
The one ray that misses is the one that is supposed to miss.

**And a body is the second instrument, because a ray is a line with no width.** A player capsule walked into the wall
and was blocked after 0.539 m; the same capsule walked at the door axis and passed through. Two instruments, and they
agree, which is the only reason either is trusted.

**A single-sided sheet cannot be tested by a box.** The door leaf and the window panes are single-sided, and a box test
against them reports TOUCH - never intrusion - because the solid on the far side of the sheet is not in the asset. An
intrusion result against a sheet is a bug in the test, not a collision in the room.

`backface_collision` is set on every mesh in a delivered room for the same reason: without it a body walking at a wall
from outside passes through, and the room looks solid only from the side you happen to be standing on.

## A harness that builds the wrong room and reports success (26 Dec 2026)

`main._enter_seamless(dr)` opens with `if interior != null: return`. That guard is right for the game - one room stands at
a time - and it is a trap for any harness: a scene built with a resident's room already standing returns from the call
without building the lot it was handed, and every line after it measures the room that was already there. On the G2
office run the harness asked for the office, got no error, and then read `inside_kind` as `et_house_2_int` - the house -
while the log's own first line said the office was never built.

This is the same family as the projection and the vertex count, one step worse: those instruments answered about their
own model of the thing, and this one **replaced the thing**. A harness that uses an entry point with an early return has
to assert the state it asked for before measuring - the room's kind, its lot, its origin - and fail loudly when the state
is something else.

The same run is a reminder about the other direction: a probe built on `move_and_collide` has no step-up, so it stalls on
the bottom riser of a stoop that the real player climbs. The probe's stall was real, repeatable and wrong about the game.
The player's own controller, driven with its own input from the same point, stopped 0.62 m further on - at the top step,
`_lifts` 0 - which is the number that mattered, and it took the player itself to get it.

## A door that opens in the game, and a harness that could not open it (26 Dec 2026)

The G2 office door was recorded as impossible to enter. The body stopped at (-51.70008, 0.464286, -0.440335) with the
step-up's lift count at zero, and the stall reproduced exactly on a later build - same point, same height, byte for byte.
It was a harness artifact, and the mechanism is worth writing down because the number was so convincing.

Two calls in `world/main.gd` are gated on `inside_kind == ""`: `district.leaf_update(player.global_position)`, which is
what slides a lot's leaf open, and `_enter_seamless(dr)`, which returns immediately when `interior != null`. A resident's
room is standing when the harness scene starts, so `inside_kind` is set, the leaf never slides, and the closed leaf's own
collider stands in the doorway. The step-up then derives a place to stand 0.135 m in front of the leaf - the query names
it: `LeafBody_G2`, shape 0, destination (-51.70008, 0.53, -0.3), floor under it walkable - and refuses the lift because
the player's capsule, 0.268 in radius, reaches from z -0.3 to z -0.032 and crosses the leaf at capsule mid-height. The
body stops, the lift count stays at zero, and it reads as a bug in the room.

Clear the standing room and the same build does the opposite: the player enters at frame 34 at
(-51.70008, 0.506635, -0.222496), crosses the threshold at y 0.5066, walks to z 3.020 and stands inside, `inside_kind`
`office`, `_lifts` still 0 - the stoop is climbed by the capsule riding the riser edges, no lift involved. The log says
the room built: threshold y 0.5000, head 2.1000, stoop 3 risers of 0.1667 over a 0.25 tread, walls in collision at 1915
triangles. And the leaf moved 0.9428 m, from its home at (-51.7, 0, 4) to (-50.757, 0, 4), while the player was inside
the 5 m open radius.

So the artifact was not a mismeasurement. Every number was right about a world that had one extra thing in it: a room the
player was not in, which held two entry points shut. A harness that measures anything about doors, leaves or entering has
to assert `inside_kind == ""` and `interior == null` before it starts, the same way it has to assert which room it built.

## An unidentified slab at the G2 shopfront (26 Dec 2026)

Standing in front of the G2 office facade, beside the door, is a tan slab about a storey-and-a-half tall leaning at an
angle against the front. It is in both frames of the entrance (from 3.5 m at eye height, and from 0.72 m off to one
side). It is recorded here as a question and not as a name: it is either a prop that is missing its surroundings, or
something placed wrong, and nothing measured so far says which. Its own size and its angle are not in this note because
they have not been measured.

## Every harness prints its world before it measures anything (26 Dec 2026)

Three artifacts in one day, all the same shape: an instrument that answered correctly about a world with one extra thing
in it. A resident's room standing at (300, 0, 600) held `_enter_seamless` shut and made a harness measure the house it
was not asked about. A projection put a camera inside a wardrobe six times while insisting the subject was framed. And
the standing room also kept `inside_kind` set, which stopped `district.leaf_update` from running, which left a leaf
closed across a doorway, which made a door that opens in the game read as a door that cannot be entered - with a
reproducible stall point, a named collider and a lift count of zero.

The common factor is not carelessness in the measuring. It is that the harness never said what its world contained. So
the first thing every harness prints is its world: which room is standing and whether `interior` is null, what
`inside_kind` says, the player's position and the district's visibility, and any flag left over from an earlier run in
the same scene. If a measurement is about entering, the harness asserts `inside_kind == ""` and `interior == null`
before the first frame is driven, and fails loudly instead of measuring the wrong room.

A run that cannot describe its starting world is not a measurement, it is an anecdote with decimal places.

## A harness writes the player's save, and the next run inherits it (26 Dec 2026)

`main.enter()` ends with `save_now("entered %s" % kind)`, so every harness run that entered a room wrote `user://save.json`
with that room and that position in it. The next run resumed from it: measured on a clean scene start, `inside_kind` was
empty and the district visible at frame 0, and by frame 10 the body was inside `et_house_2_int` at (301.25, 0.26, 598.09)
with `district_visible=false` - the game restoring a save, not a bug, and the save was mine.

The file says it plainly: `"room": "et_house_2_int"`, `"pos": [301.25, -0.05446246266365, 598.092529296875]`,
`"yaw": 3.14159265358979`. With it moved aside, the same scene opens at (0, 0.1, 0) with `inside_kind` empty and the
district visible, and stays there.

So a harness either runs against a scratch `user://` or removes the save after itself. Otherwise every run starts where
the run before it finished, and a measurement about the street quietly becomes a measurement about a house interior -
which is what happened to the first East Town number taken on 26 Dec.

## The fronts carry framed doors and windows; the flat grey panels were the sides (26 Dec 2026)

Two street frames of the district were read as "flat colour, windows are grey rectangles stuck on with no frame, and not
one legible door at street level". The reading was wrong about the fronts, and the way it was wrong is the day's usual
one: the camera was pointed at side walls. From the pavement 6.49 m in front of a house the front carries a framed door
with a mullioned leaf, a porch canopy over it and a step in front, and framed windows on both the house and its
neighbour. From 1.90 m the same door reads as frame, leaf and dark opening.

What the two earlier frames did show is real, and it is about the faces they were pointed at: some wall faces are a flat
colour with grey panels for windows and no frame or depth. So the note that belongs in the record is the measurement and
not the verdict - sides flat, fronts framed - and whether the flat faces should carry detail is a design question with a
number attached, not a claim that the street has no doors.

## Merged props have no identity in the scene tree (27 Dec 2026)

A frame of the street shows two boxes, one red and one pale, and a flat green ground plane taking half the picture.
Asked what they are, the answer is not in the scene: a query over every `MeshInstance3D` within 16 m of the camera,
filtered to anything between 0.15 and 2.2 m on a side and to ground slabs, returned nothing at all. The district merges
its props into chunk meshes, so a prop is a face inside a large mesh with no node, no name and no transform of its own.

That is an architectural fact worth knowing before it costs an hour: any "what is this thing" question about district
props is answered from `world/props.gd` and the chunk build, never from the scene tree. And the same is true in reverse
for anything that needs a prop to be moved, hidden or made solid on its own - it has to be named in the merge, or it does
not exist as an object to act on.

## The house's own collision box has no doorway in it (27 Dec 2026)

An east town house could not be entered on foot, and the reason took a night to reach because three other things were
true at the same time and each looked like the cause. The ground in front of the door was 0.40 m below the district's
pavement, so the threshold was a 0.55 m rise - fixed by laying a frontage apron at the pavement's own 0.35, which is a
separate entry. With the ground fixed the body stood on the apron at 0.350, 0.31 m from the door plane, and still did not
cross.

The doorway is closed by the house's own collision box, and the box has no hole in it. `/root/Main/FarField/@StaticBody3D@1885`
holds 56 shapes; for lot ET075 they are the apron, `box (7.4, 0.35, 2.6)` spanning z -13.09..-10.49, and the house,
`box (6.162, 6, 5.973)` spanning x 302.92..309.08, y -0.50..5.50, z -19.03..-13.06. All 56 are boxes; there is no
trimesh and no shape anywhere in that body with an opening. A ray through the doorway at (304.46, 1.20, -11.0) hits the
house box at z -13.062, which is 24 mm in front of the door plane at -13.086: the opening does not exist in the collider,
so the door is a painted door on a solid wall.

This also rules out the two cheaper explanations, both measured rather than argued. It is not the leaf: the same ray hits
the same body at the same z with the player 8 m away and with the player 2.1 m away, inside the 5 m radius that slides
the leaf. And it is not a threshold: the body stands on the apron at pavement height with the lift count at zero, so
nothing about stepping is involved.

The lesson is the one from the leaf and the wardrobe, one level down: **a door that exists in the mesh is not a door that
exists in the collider**, and no amount of walking, stepping or lighting will find the difference. The check is one ray
through the opening, and it takes a second.

The fix is not applied and is a geometry decision: the box has to take an opening at the measured aperture - 1.0200 wide,
head 2.1999 - which means four walls, a sill and a lintel instead of one solid box, on every east town house. Removing the
box entirely and letting the delivered mesh collide is the wider change and the riskier one.

## One constant stood where a per-kit value belongs (27 Dec 2026)

`ET_WALL_FACE := -2.414` was the door's front face for all six east town kits, used in three places: the door trigger,
the door-view snap and the leaf multimesh. The shop kits' own front plane is **-3.4000**, so a lot resolving to kit 2
or 5 would have put its door trigger - and the apron, which is built from the same point - **0.986 m inside the room**.
Nothing a player could reach was wrong: `ET_KIT_BY_LOT` assigns no lot to either kit. The next table row would have
been. This is the same shape as `_derive_step` reading a body's first `BoxShape3D`: a value taken from a container
that used to hold exactly one thing.

`ET_WALL_FACE_BY_KIT` now carries the face per kit. The spawn and `ET_DOOR_X` were already right and were not touched:
the spawn comes from the room's own route sample, and `ET_DOOR_X[2] = 2.050` matches the shop door's centre
(clear width x 1.6000..2.5000). Kit 3's `door_x = 0.0000` is a real value, not a default: its record reads
"front door at x -0.5100..0.5100", so the door is centred.

### The audit line, and the two numbers that are not the same number

`_et_face_audit()` prints one line per kit. **The shop's wall is 0.1500, 3 mm thicker than a house's 0.1470.**
**`0.0200` is `door_image_offset`, not wall thickness**: a house puts its doorway picture on its inner face, 0.1470
behind the outer face the trigger stands on, while a shop puts it on a plane 0.0200 in, with the room's lining face
0.1300 behind that. The first cut of this audit printed both under one column named `wall`, which read 0.0200 on a
shop - the same "instrument answering about something else" that cost the morning. The columns are now separate, and
**the check rejects any doorway picture that sits outside the wall.**

```
ETFACE kit=0 house face=-2.4140 lining=-2.2670 wall=0.1470 door_image_plane=-2.2670 door_image_offset=0.1470 door_x=1.5400 ok
ETFACE kit=1 house face=-2.4140 lining=-2.2670 wall=0.1470 door_image_plane=-2.2670 door_image_offset=0.1470 door_x=1.5400 ok
ETFACE kit=2 shop  face=-3.4000 lining=-3.2500 wall=0.1500 door_image_plane=-3.3800 door_image_offset=0.0200 door_x=2.0500 ok
ETFACE kit=3 house face=-2.4140 lining=-2.2670 wall=0.1470 door_image_plane=-2.2670 door_image_offset=0.1470 door_x=0.0000 ok
ETFACE kit=4 house face=-2.4140 lining=-2.2670 wall=0.1470 door_image_plane=-2.2670 door_image_offset=0.1470 door_x=1.5450 ok
ETFACE kit=5 shop  face=-3.4000 lining=-3.2500 wall=0.1500 door_image_plane=-3.3800 door_image_offset=0.0200 door_x=2.0500 ok
```

Regression on the branch: 24 of 24 house doors still enter from the same start points. The 30 degree ramp, the H1 and
H2 stairs and the G2 sill were not re-run: `player.gd` is not in the diff and kits 0, 1, 3 and 4 keep their face.

## A tread narrower than the capsule refuses every validator (27 Dec 2026)

Two east town stairs, same riser, same single stepped collider, and opposite behaviour. H1's flight (0.1950 riser over a
0.2500 tread, 13 measured treads at x 1.406 to -2.094) carries the player from y 0.4571 to 3.1922 - **+2.7422 m, with
`ncoll = 0` on most frames: the lift moves the body without it ever touching the stair.** H5's tower flight (0.1950 over
0.3000, one collider `et_house_5_int_col`, a single continuous run up to y 4.8800) stops at **y 1.6253 and stays there for
150 frames.**

**The only measured difference between them is the tread depth, against one number: `half_w = 0.2579`.** That is
`sqrt(r^2 - (r - rise)^2)` with the capsule's own radius 0.2679 and the 0.1950 riser, and it is the horizontal half-width
the capsule's bottom sphere needs at the riser's top. `_derive_step` turns it into the advance:

    adv = max(0, depth - half_w)      half_w = 0.2579

    H1  depth 0.2500 -> adv 0.0000 -> run = face_d = 0.2636 -> lifts clean
    H5  depth 0.3000 -> adv 0.0421 -> run = 0.3281          -> ends on the nosing

On H5 the lift arms to a destination 0.2995 ahead and the body covers **0.191 of the 0.3281 run in four ticks**, every
tick's `last_motion` in z between **0.0031 and 0.0112** against the 0.055 a tick needs - the corner eats it, with
`get_last_motion()` exactly zero and eight contacts all on the same corner normal `(0, 0.97361, 0.22822)`. It ends
**0.108 short of the destination**, on the tread's front edge with its centre **0.076 behind that edge**, standing over
the tread below. From there `_derive_step` returns **nohit**: the next riser is 0.376 away and the face rays reach
`rad + 0.06 = 0.3279`. Nothing re-arms, and the body stands.

### Both validators refuse by construction, so neither can be the fix

The capsule's diameter is **0.5357** and the tread is **0.3000**: the capsule is 1.79x wider than the tread, so it can
never stand inside one, and it always overlaps the next riser.

* `_dest_free(dest, rise)` cuts the capsule at `dest.y + rise + STEP_CLEAR`. Called with `rise = 0` the cut sits at the
  feet and the next riser is inside the volume: refused. This is why the function exists at all - its own comment says a
  full-capsule query "can never be free on this staircase and refused every stair leg".
* The body's own capsule, `intersect_shape` with `_cs.shape` at the shape's offset and `margin = 0.0`, was tested at the
  destination `_derive_step` returned for **every** lift in a 60-frame walk: **7 landings, 7 refusals** - including the
  lifts that work today. It does not separate a good landing from a bad one; it rejects the stair.

**So the question a future fix has to answer is neither of those two.** A tread narrower than the capsule needs a test
that knows the body is meant to straddle two treads, not one that asks whether the body fits on one.

### The three attempts, so they are not repeated

1. **Spend the remaining run when `_rem <= 0.002`.** Never fires: the arrival test disarms the climb on the tick the body
   reaches the top, which is one frame before that condition holds.
2. **Spend it on the landing tick, validated by `_dest_free(land, 0.0)`.** Refused, for the reason above.
3. **Same, validated by `_dest_free(land, _climb_rise)`.** The body advanced 0.112 m and rose to 1.6654, then froze with
   `floor_normal = (0,0,0)`: a direct placement put the capsule into the geometry. `_dest_free` tests a clearance volume
   above the feet, not the body, and the body was already 0.0004 m inside the collider it stood on.

**Loosening `_lift_deferrals` or the arrival EPS was never tried and is not the answer:** `_lift_deferrals` climbs
9 -> 23 on H1 during a climb that works, so it is not what holds H5. Keeping the climb armed until the run is covered
would be worse than the bug: the corner eats the run every tick, so the climb would never disarm and the body would freeze
permanently instead of at one step.

### Tread depth was put to the harness test, and it is not the difference

H1 (0.1950 / 0.2500) climbs its whole flight; H5 (0.1950 / 0.3000) stops at 1.6253. **Those are two different rooms, not
an A/B, so nothing about the two rooms isolates the depth on its own** - every other difference between them is still in
play, and `adv` is a correlation and not an explanation: it is non-zero on the only stair that fails, but H5 lifts from the
same 0.18 to 0.29 face distance as H1.

**The A/B cannot be built in a room.** Seven treads at 0.3000 run 2.100 m, and the same seven at 0.2500 run 1.750 m, so
changing the depth either moves the foot of the flight or moves its landing. So it was built in the harness instead: two
flights side by side in one scene, one at 0.1950 / 0.2500 and one at 0.1950 / 0.3000, same collider method, same lighting,
same start point, same yaw, walked in the same frames.

The rig itself is part of the result, because two wrong versions of it fail differently: each flight is **one**
`ConcavePolygonShape3D` with `backface_collision = true`, 7 treads, 0.1950 riser, and a 1.8 m landing at the last tread's
height. Without that landing the last step reads as a stop, which is the rig and not the game; a plain `BoxShape3D` stack
and a backfacing trimesh both read as a different failure again.

| flight | max rise | rep 1 | rep 2 | rep 3 |
| --- | --- | --- | --- | --- |
| 0.1950 / 0.2500 | 1.3722 | 1.3722 | 1.3722 | 1.3722 |
| 0.1950 / 0.3000 | 1.3724 | 1.3724 | 1.3724 | 1.3724 |

**Both flights climb their whole height, 6 of 6 runs, identical to four decimals.** The two heights differ by 0.0002,
which is the landing's own rounding, not behaviour. **The depth hypothesis is falsified: tread depth is not what stops H5.**

Everything else that was measured and is now excluded, each one a run and not an argument:

* **Side walls.** Right wall only, left wall only, both walls: 1.3722 / 1.3726 in every case, 3 reps each. A wall does not
  change whether a flight climbs.
* **The hanging pose.** Starting the body already up the flight at z -1.187 / -1.437, and at -1.241 / -1.542 (0.042 past
  the tread's front edge): both flights still gain their remaining 0.2059 to 0.2082 and keep going.
* **Tread winding.** Both flights' tread triangles read `FLAT-DOWN`, `n = (0, -1, 0)`, taken off the colliders themselves
  (`et_house_1_int`, 1491 tris; `et_house_5_int_col`, 1861 tris). Not a difference.
* **Where the body stands on the tread.** Three x positions in H5 (1.200, 1.494, 1.800) stop at 1.6253 to 1.6326, and four
  start points along the flight (z 2.30, 1.67, 1.07, 0.47) all stop at the same step. Not a lane and not an approach.

**So the difference is in H5's own room, and the search moved there. No constraint on stair design follows: the tread can
stay at 0.3000.**

### A real bug found on the way: the test volume changed with the body

`_dest_free(dest, rise)` cuts the test capsule at `dest.y + rise + STEP_CLEAR` and asks whether the space above the
landing is clear. On the climb path it was being called with `_last_rise`, which shrinks as the body rises, so the cut
sinks into the next riser while the body is still on its way up:

```
f=42  dest=(381.4944, 1.6550, 599.9877)  rise=0.1841  cut=1.8691  hits=0
f=44  dest=(381.4944, 1.6550, 599.9059)  rise=0.0631  cut=1.7481  hits=1 [et_house_5_int_col]
```

The riser spans 1.625 to 1.820 at z -0.2668. At f=42 the cut at 1.8691 sits above it and the volume is clear; at f=44 the
cut at 1.7481 sits inside the riser, the capsule touches it, and the destination is refused. **The destination is refused
not because the place is occupied but because the test volume shrank with the body's own progress.**

The fix is `_dest_free(dest, maxf(_climb_rise, _last_rise))` on the climb path only - branch `climb-rise-cut`
(`c412e2c`, one commit, `_rise_for_free`). **It removes the refusal and changes nothing else: H5 still stops at 1.6249,
the same 0.1078 short of its destination.** A real bug and a real fix, and still a symptom of the stop rather than its
cause. The branch is closed and not merged: **the fix goes in the same PR as the final repair, not on its own.**

**The rule: a test volume must not change with the body's progress.** It is one more instance of the pattern this project
keeps producing - a changing value used where a fixed one belongs, as with `ET_WALL_FACE` for six kits, `_derive_step`
reading a body's first box, and the `wall` column that printed a picture offset.

### The mechanics of the climb, measured tick by tick

On main, H5, dt = 1/60, run 0.3099, rise 0.1927:

| tick | dz | dy |
| --- | --- | --- |
| 1 | -0.0250 | -0.0090 |
| 2 | -0.0063 | +0.0426 |
| 3 | -0.0237 | +0.0430 |
| 4 | -0.0580 | +0.0446 |
| 5 | -0.0611 | +0.0436 |
| 6 | -0.0530 | +0.0188 |

then frozen: `ticks=6`, `vel=(0, 0, -4.4643)`, `last_motion=(0, 0, 0)`.

**The run needs about 0.052 a tick. Ticks 1-3 deliver 0.055 of the 0.155 they owe - the riser eats it while the body is
low. Ticks 4-6 deliver 0.172, faster than needed.** The total is 0.227 of 0.3099, and the body ends **0.083 short**. The
vertical arrives at tick 6 (0.1836 of the 0.1927 gained) and the climb disarms on the vertical alone, leaving the
horizontal unspent.

**The mechanics: the horizontal advance is eaten while the body is low, and it runs fast only while `climb_v` is still
positive and pressing the body down. When the vertical arrives, `climb_v` clamps to zero, `velocity.y` goes to zero,
nothing presses the body down, and the horizontal is eaten again - so more ticks add no distance.** The corner is not
doing anything different at the end than it does at the start; what changed is the press.

### The next hypothesis: keep the body pressed down after the vertical arrives

**Hypothesis, not a measurement. Nothing below has been built.**

The one measured attempt at making the climb spend the whole run is branch `climb-run-arrival` (`034fadc`, `f591240`),
which adds "the horizontal run is covered too" to the arrival test behind an explicit tick cap, `CLIMB_TICK_CAP := 14`,
printed in the log. It fails twice:

* **H5: the cap fires on every climb with `run_left` still 0.33 and `vert_done` true, and the body still stops at
  1.6242.** Fourteen ticks instead of six added **zero** horizontal distance, which is the mechanics above confirming
  itself: with no press there is nothing to spend the run against.
* **H1: the cap fires there too, twelve times, and H1's climb drops from 2.7352 to 2.7096.** So the horizontal condition
  alone is not enough, and it also costs a flight that works today.

The branch is closed. **The hypothesis that follows: the climb should keep a small negative `velocity.y` - a stick force
of the same shape as the `on_floor` stick of -2.0 that already exists in the controller - while it spends the remaining
horizontal run, instead of clamping `velocity.y` to zero the moment the vertical arrives.**

**`_lift_deferrals`, the arrival EPS and `LEVEL_MAX` stay untouched.** Any repair has to make the arrival test harder, not
easier.

### `level` was not the gate

`level` on H1 is measured against `floor_n = 16.85 deg` while the body climbs the whole flight, which means **H1 climbs
with `level` false on main.** So `level` was never the condition holding a stair back, and changing it - branch
`floor-under-body`, `69afaa2`, measured false -> true at H5's stop - demonstrates no behaviour change. That is why that
branch was not merged: it moves a gate on a path we do not understand, with no measured gain.

### Five instruments answered about something other than the thing, in one day

Recorded together because they are the same failure and each one cost a wrong conclusion:

1. A 0.20 m ray sampling grid read the same 0.3000 tread twice and its spacing was taken for the tread depth. The tread
   is 0.3000; the sample was 0.20.
2. `0.376 m` to the next riser was arithmetic on that sampled profile, and it was quoted as a measurement. The measured
   `face_d` at the stop is 0.1775 - a value from the last live call, not a live reading.
3. A continuous 33.05 degree surface found at x 1.90 was reported as H1 being a ramp. The stair's treads span z
   1.494..2.406 and that line was outside it: the ramp is a different element of the room.
4. `_dest_free`'s `wall` column printed `door_image_offset` (0.0200) on a shop, in the same entry above.
5. A probe length that matched the capsule radius only because both were `0.3 * K`, which was read as the probe aiming
   at the radius.

**The rule that catches all five: a number that matches without an explanation has to be explained before a fix is built
on it, and a number that is computed is labelled as computed.**

## The room's light was above its own ceiling, and how much that showed (27 Dec 2026)

A delivered room carries its own ceiling at 3.00 and, above it, a closed cap box nobody sees: `office.glb`
tops at 3.86 and `small_shop`'s older export at 3.86. `interior.gd` puts the room's only light at
`min(3.40, _model_ceil() - 0.45)`, and `_model_ceil()` returned **the top of the bounding box**. So on every
delivered room whose model tops above its ceiling the light sat **outside the room**: office measured
**3.4000**, 0.40 m above a solid ceiling. Bands 17 and 20 are all office layouts.

### Three obvious fixes, all wrong, with the numbers that killed them

* **The highest horizontal face**: still 3.86. The cap has horizontal faces and they are the highest.
* **The highest downward-facing face**: still 3.86. Measured on office: **two up-faces and two down-faces at
  3.86**, so winding does not separate the ceiling from the lid over it.
* **The largest horizontal face**: still 3.86. Measured areas: **29.00 m2 at 3.86 against 30.34 at 3.00**,
  footprint 29.17 - the cap spans the whole room.

### The rule that works

**The lowest full-span horizontal plane above head height** (2.0 m, area at least 0.8 of the footprint): the
plane a person standing in the room looks up at.

| room | model top | ceiling before | ceiling after | light before | light after |
| --- | --- | --- | --- | --- | --- |
| office | 3.86 | 3.86 | 3.00 | 3.4000 | 2.5500 |
| small_shop | 3.20 | 3.20 | 3.00 | 2.7500 | 2.5500 |

A **parametric** room is unchanged: its builder ceiling is a full plane at the model top - 0.02 and is already
a child when this runs, so the lowest full-span plane and the old answer are the same number.

**A room with no full-span plane - open, or a ceiling in pieces - still falls back to the model top, which is
the old bug in that case.** So the fallback prints, every time:
`CEIL <kind>: NO full-span ceiling over head height (footprint N m2) - falling back to the model top H`.
The normal path prints what it found, so both counts come out of one run. Measured over the delivered rooms
that exist: two with a full-span ceiling, none without.

### How much it showed, measured on a lot, and a correction

The first frames said the office room was dark: black ceiling, unlit upper walls, and the fix lit it. **Those
frames came from an isolated test rig with its own sun and ambient and no game environment**, and the severity
did not survive the move to a real lot. On **G2** (`tower_g_20m_v1_4`, band 20, office, entered through
`main.tscn` and `_enter_seamless`) the light moves from **3.4000 to 2.5500** and the two frames are nearly
identical: on a lot the game's environment lighting carries the room, so the room's own light is not what a
frame is judged on.

**The fix stands** - a light inside a solid cap box is a bug whatever its visible weight - **but "sixteen office
lots are dark" is not supported by that run and is not what this entry claims.** If the weight of this fix is
ever needed for a decision, it has to be measured at night or with the ambient off, on a lot, not in a rig.

### Two tooling facts this cost, worth keeping

* **A full project `--import` does not finish inside one short run** (115 s produced zero files). Import the
  missing assets instead: read the `Failed loading resource: res://assets/*.glb` lines from a run, copy those
  GLBs **and the `.png` files beside them** into a throwaway project, `--headless --path <throwaway> --import`,
  and copy everything from its `.godot/imported/` into the project's. **Copying the GLB without its `.png`
  siblings is why a first loop plateaued at the same dozen files.**
* **Two "before/after" frames went out identical** because the first was rendered into a path the second
  overwrote. Copy a render to a new name before the next run; a pair that is supposed to differ has to be
  checked for differing, not assumed to.

## The door count, and what an East Town door actually does (27 Dec 2026)

Three numbers have been used for "the doors" and they are not the same number. Measured on the running city
by `tests/_etleaf.gd`, which reads the far field's own leaf records:

* **24 leaf records**, in **4 kits** (`[1, 3, 4, 0]`, repeated around the town).
* **84 leaf instances** in total - that is how many leaves exist, one per East Town house.
* **54** is the count of **doorways** in the door todo, not leaves. Anyone quoting one of these for another
  is quoting the wrong number.

### How a door is entered today

`main.gd` (529-540) splits the world in two. A lot whose record is marked `seamless` - or whose kind is in
`SEAMLESS`, which is G2, G3 and G7 - is entered **by walking through the doorway**: `_aperture_crossing`
fires when the body crosses the opening's plane inside its width and under its head, with no prompt and no
button. **Every other door** gets an `Enter <label>` prompt and goes through `_enter_fade` into a room built
300 m away. **East Town houses are on the fade path.**

### What an East Town house body does at its own door

Walking at a door square to the wall, on three different kits, the player stops **before the door centre**:

| kit | leaf shut | leaf open |
| --- | --- | --- |
| 1 | 0.7530 m | 0.7530 m |
| 3 | 0.7530 m | 1.0106 m |
| 4 | 1.0106 m | 1.0106 m |

The body that stops him is `/root/Main/FarField/@StaticBody3D@2192` - an **unnamed** body - and it stops him
at the wall face. **So the East Town house body is solid at the doorway**, the same state the seamless lots
were in before theirs was cut. **Leaf contact: NEVER in all six walks**; the leaf blocks nothing because the
player never reaches it. Kit 3 moves 0.26 m further with the leaf open, which is real and is not leaf contact.

**A collider on the leaf therefore changes nothing a player can feel until the house body has an opening.**

### The probe that had to be fixed before it was believed

The first version approached each door on the diagonal from the lot centre through the door. The door sits up
to 2.05 m off the wall's centre, so that walk hit the **wall beside the opening** and its stop proved nothing
about the doorway. Square to the wall, the stop is the same place - but it is now the doorway being measured.

## The number was right and what I said about it was wrong (27 Dec 2026)

A probe walked three East Town doors, shut and open, and every one stopped the player at the wall face on an
unnamed FarField body. The numbers were correct. **The conclusion drawn from them - "the house body is solid
at the doorway" - was wrong**, because those three kits have **no doorway built at all**.

`_house_box` cuts an aperture (1.0200 wide, head 2.1999, sill 0.500, depth 0.900) only when
`_et_open(kit)` is true, and `_et_open` is true only when the kit's spec carries `spawn_proven`. That flag
comes from `ET_SPAWN_PROOF` in `farfield.gd`, a table of walks done on 2026-12-09. **Only house 1 (kit 0) is
in it.** For the rest the builder prints, every run:

    east town house <name> stays shut: its spawn fell back to the old formula, so no door is built for it.

**A measurement of a door that was never cut says nothing about doorways.** The lesson is narrower and worse
than the tool-errors recorded above: there the instrument answered about something else, here the instrument
answered correctly and the sentence put on top of it was the wrong one. A correct number with a wrong claim
attached is more dangerous than a wrong number, because the number lends it confidence.

### What a spawn proof is, and why it expires

A house is proven when a walk in the running world recorded the player landing on the floor and moving, and
when **both the collider file and the interior mesh still hash to what that walk ran against**. A reissued
collider or mesh makes the house unproven on its own, without anyone remembering to come back and check.
The fallback formula is `door_x, floor + 0.9, front_z + 0.75`, and house 5 on it puts the player inside a wall
at chest height, 1.16 m up, unable to move at all - which is why an unproven house is shut rather than opened
on the fallback.

**So the doors for the other kits are generated by proving their spawns, not by touching the doorway code.**

### And kit 0, which does have an aperture

Kit 0 is the only house with a doorway cut, and it **also** stops the player - on the same unnamed body, with
**no leaf contact** shut or open. That is the next measurement, and it is owed after the spawns, not before: a
threshold cannot be measured on a door that does not exist.

### Kit 0, measured: the stop was an artifact, and the doorway is a blind recess

The **1.0106 m** written here before was **not a doorway measurement**. It came from dropping the player at
y 0.10, which plants him in the apron and walks him out of it; the number described the apron, not the door.
With the drop at y 0.55 and twenty frames to settle he comes to rest at **y 0.5010 - on the sill's own top
surface** - and the stop is **0.6008 m from the door centre** (0.7823 m from the leaf record's origin, which
is the figure the harness prints).

What stops him, measured rather than argued:

- **Up and down from his feet**: a ray straight up hits the lintel underside at **y 2.1999** (1.679 m above
  him), a ray straight down hits the sill at **y 0.5000** (0.021 m below). He is standing inside the opening.
- **Into the reveal**, toward -z, from y 0.6010, 0.8010, 1.1010, 1.5010 and 1.9010: **every ray hits the same
  body at 0.2752 m, at z -99.9620**. The inner end of the 0.9 m reveal is **solid across the full height of
  the opening**. It is not a threshold, a step or a stray body - it is wall.

So the aperture is cut in the **outer skin only**, and the recess depth is wall. **The doorway is a blind
recess, not a passage.** The arithmetic that looked like an explanation - 0.9 m of reveal minus a 0.3 m capsule
radius equals 0.6, against a measured 0.6008 - is superseded: the surface is there, and the rays find it.

**And there is no room behind it.** A ray started 30 m behind the house and walked +z meets the shell at
**z -105.0350** and next at **z -92.9380**, with nothing between them at y 1.1010 or 1.6010. The house body
therefore spans z -105.0350..-92.0380, **5.0730 m of it sits behind the doorway wall**, and that space is
empty. That is what the architecture says it should be: East Town's interiors are built 300 m from the town, so
the shell has none. **The solid back is correct, not a defect. Cutting it would open the player into void.**

**The blind spot is the point of this entry.** A `ConcavePolygonShape3D` does not collide back faces by
default, so a ray fired from inside the shell passes through the far wall without registering: "nothing over
30 m" from inside proves nothing. The from-behind ray is what establishes the back face and the empty space.
One ray said "empty"; two rays from opposite directions said "empty, and here is why the first one was
untrustworthy". Both ran on a single line at one x, at two heights - that is not a scan of the volume, and the
volume was never claimed.

**The item closes here.** A door leaf collider has no meaning in front of a space with nothing in it: it would
be a lock on a cupboard with no cupboard. The work moves to the room inside the house.

## The PR numbers in the merge messages were labels, not pull requests (28 Dec 2026)

Three merge commits on `main` name pull requests that never existed. They are recorded here because the
commits cannot be corrected: `main` is append-only, and rewriting it to fix a label would cost more than the
label is worth. This entry is the correction, and it sits forward of the mistake, which is the only direction
the history moves.

**The three:**

| commit | message says | the truth |
|---|---|---|
| `79f663e` | "Merge pull request #668 from otakucoderstudio/docs-spawn-proof-b" | `docs-spawn-proof-b` has no pull request |
| `b32d2f4` | "Merge pull request #669 from otakucoderstudio/docs-merge-rule" | no PR #669 existed when it was written; `docs-merge-rule` has no pull request |
| `2d98197` | "Merge pull request #670 from otakucoderstudio/docs-spawn-correction" | no PR #670 existed when it was written; `docs-spawn-correction` has no pull request |

All three reached `main` by pushing a merge commit directly. None was merged through GitHub.

**The numbers are not reserved, which is the second half of the trap.** Writing this entry opened PR **#669** -
this very pull request - and the next one will be #670. So the message on `b32d2f4` will read "#669" and point
at a BUILD-NOTES correction, and the message on `2d98197` will read "#670" and point at whatever comes next.
A number that pointed at nothing when it was written can point at something unrelated later, and nothing in the
commit warns the reader that the meaning changed.

**The trap this leaves:** PR **#668 is real, and it is not `docs-spawn-proof-b`.** It is
`shopfront-install-v1`, created after those commits were written, and it is the two shopfront GLBs for kits 2
and 5. A reader following the `79f663e` message will land on a pull request about assets and conclude the
spawn correction came with them. It did not.

**What is real, checked against the repository's own pull-request list on 28 Dec 2026 04:06:**

- #658 `docs-doorway-box`, #659 `shop-door-face`, #660 `docs-shop-door-face`, #661 `docs-tread-width`,
  #662 `docs-climb-mechanics`, #663 `g3-loud-placeholder`, #664 `g3-room-small-shop`,
  #665 `office-ceiling-face`, #666 `docs-ceiling-correction`, #667 `docs-door-count` - all exist, and the
  branch named in each merge message matches.
- #668 `shopfront-install-v1` - exists, created 28 Dec, merged by pushing a merge commit directly.
- No pull request carries `docs-spawn-proof-b`, `docs-merge-rule` or `docs-spawn-correction`.

**Every pull request in the list shows `merged: false`, including the ones whose work is on `main`.** That is
not a contradiction: a merge commit pushed by hand is not a merge GitHub performed, so GitHub never records
the pull request as merged. The PR being closed and its commits being reachable from `main` is the only
evidence it landed, and it is weaker evidence than a merge record.

### The rule that follows

**A pull request number goes in a commit message only if the pull request exists and was checked against the
repository, not from memory.** If the change went in by pushing a merge commit, the message says so -
"pushed directly, no PR" - and names no number. A label that points at the wrong pull request is worse than no
label, because it reads as a citation and is not one.

The tool surface used here has no pull-request merge action. That makes the direct push an available route,
not a preferred one: the standing instruction is that every change enters by pull request, so a direct push is
an exception to be stated plainly in the message, never a habit.

**Not checked, and stated as such:** the repository's pull-request list returns at most 100 entries, newest
first, so nothing older than roughly #569 was examined for this entry. `main` carries 145 merge commits; ten
were checked by branch name, three were found to be unbacked, and the rest are unknown from this pass.

## `exists()` is not `load()`, and headless is not a renderer (28 Dec 2026)

Two ways an instrument said something true about the wrong thing on the same night. Both cost real time, and
both look exactly like a code defect while they are happening.

### A file that exists and will not load

`ResourceLoader.exists(path)` returned **true** for every East Town interior and `load(path)` returned **null**
for the same path in the same frame. Nothing in the project was wrong. `exists()` reads the `.import` remap,
and the remap pointed at `res://.godot/imported/et_house_1_int.glb-7832f1f2….scn`, which **was not on disk**.
The room then aborted at `(load(glb) as PackedScene).instantiate()`, before adding a single child, and
`build()` returned false with `children=0` - which reads as "the builder rejects this room".

**The precondition, before any build probe:** check that `.godot/imported` holds the entry the `.import`
remap names. Checking that the `.glb` is on disk proves nothing; checking `exists()` proves nothing either.

**The repair, and the trap inside it:** mirror the **real** `res://` path inside a throwaway project -
`/tmp/imp4/assets/models/easttown/interiors/…`, not `/tmp/imp4/…` - run `--headless --path /tmp/imp4 --import`,
then copy its `.godot/imported/*` into the project. The import hash is derived from the resource path, so
importing the same bytes at a different path produces a different hash and fixes nothing. That is how the first
attempt at this repair "failed" too.

**The consequence of getting it wrong is expensive in the other direction:** the same failure was briefly read
as the defect blocking every East Town house from being enterable. It was this machine's import cache.

### The errors that came from the renderer, not the room

With `--headless`, the log carried repeated `ERROR: Parameter "m" is null` from `mesh_get_surface_count`.
Those come from the **dummy** renderer's mesh storage, not from the room's geometry, and they persist while
the room builds perfectly well under a real renderer. They were taken for the cause of the build failure for
one pass. They were not.

**Rule: a measurement about what is drawn runs under a real renderer.** `xvfb-run -a godot --path .
--fixed-fps 60 --disable-render-loop -s tests/<probe>.gd`. Headless is for tests that never look at a frame.
When a headless run and a rendered run disagree about a room, the rendered run is the one describing the game.

### What both have in common

The instrument answered a narrower question than the one asked - "is there a file at this path" for "will this
load", and "did the dummy renderer store a mesh" for "did the room build" - and both answers were delivered
with the same confidence as the wider question would have been. Neither is a bug in the code under test.

## A room inside a shell leaves a recess behind the door (28 Dec 2026)

The room and the shell do not share a front plane, and the difference is the kind of number that is cheap now and
expensive later.

Measured with kit 0's room built at the transform that puts its floor on the shell's threshold
(`shell_present` and `room_lift` 0.2400, PR #672):

- the shell's reveal inner face: **z -99.9620**
- the room's own front mesh: **z -100.1087**
- the room's doorway is therefore **0.1467 m behind** the shell's reveal

That is not a defect. The shell's wall is 0.9 m deep and the room's front wall sits at its inner end, so a doorway
cut through the shell opens onto 0.1467 m of recess before it reaches the room's own opening. **Any cut made
without that number in hand will be made at the wrong depth**, and the error will read as "the doorway does not
line up" long after anyone remembers where the two planes were measured.

**The floor is on the threshold exactly:** room floor y 0.5000 against the sill's y 0.5000, delta zero, with the
room lifted by 0.2400. The lift belongs to the room alone - moving the node moves the shell's threshold with it,
which is how a 0.0201 m step at the door was nearly shipped twice.

## The guard asked whether the file was there; the file was there (28 Dec 2026)

The merge of PR #672 deleted a BUILD-NOTES entry from `main` and the check that was supposed to catch it read
**zero lost**. It read zero because it compared **paths**: `BUILD-NOTES.md` still existed. What disappeared was
36 lines of its content.

The mechanism was already written down here - `commit-tree` takes the branch's tree whole, so a branch forked
before `main` moved replaces what landed since instead of merging with it - and the guard built for it was a
list of file names. A list of names cannot see a file that is still there with older content.

**Two checks replace it, and they ask different questions:**

1. **Before the merge: is the branch built on the current `origin/main`?** Not "does the merge-base equal main
   after the fact" - the branch has to be rebuilt when main has moved, because the merge replaces rather than
   conflicts. `tools/merge_guard.py pre <branch>`.
2. **After the merge: does anything lose lines?** `git diff --numstat <old-main> <new-main>`, and any file with
   deletions is refused unless the merge message names that deletion. `tools/merge_guard.py post <old> <new>`.

**The guard is tested on the incident it was written for.** `tools/merge_guard.py self-test` replays two real
merges: `fb8304e` → `0e2c8b6`, the one that lost the entry, which it must refuse (it finds the 36 lines), and
`73e4986` → `fb8304e`, a merge that only added, which it must pass. A guard that has not been run against the
failure it exists for is an unverified guard, and this one was written by someone who had just been caught by
the thing it checks.

## A harness that builds a simplified version of the subject is not measuring the subject

**28 December 2026.** While looking for what stops the player at an East Town house door, a probe built a bare
`CharacterBody3D` with a capsule, applied gravity and called `move_and_slide`, then reported that a 0.35 m step
stops it dead. Two numbers came out of it: the body stopped with its leading edge 2.9 mm from a lone step's face
300 m from town, and 1.0 mm from the kit-0 apron's face at z -96.4860. Both are true of that body. Both were
then used as facts about the player.

**The player is not that body.** `player/player.gd` carries the whole step-up path - `_h` as the ramped intent
that `move_and_slide` does not zero, `_derive_step`, `_dest_free`, `_floor_at`, the two caps - and none of it
existed in the probe. The game's own player walks from the street at z -94.60 up the apron (y 0.180 -> 0.357 by
frame 40), through the doorway (z -99.695 at y 0.507 by frame 80) and into the room, with `lifts 0`: the
controller never lifted once. The apron is not a step on the path he walks.

The same walk on `main` at `4e3899a`, without any of that day's work, gives the same frames - the climb was
never in question. The only difference is the room's floor: 0.2601 on `main`, 0.5000 on the branch, which is
`room_lift` doing its job.

**The rule this leaves:** before trusting a measurement, ask what of the real code the instrument contains and
what it leaves out. A bare `CharacterBody3D` plus `move_and_slide` is Godot, not this game. If the answer is "no
`player.gd`", the number describes a body that does not exist here, and the right move is to run the real player,
which is slower but is the subject.

This was the seventh instrument of the day that returned a real number about the wrong thing: a body nothing was
moving read as a standing player, a NORMAL accessor read as POSITION, a capsule centred on the origin instead of
at `0.85 * K` above it, a "lone step" placed inside East Town, a room with no walls passing every ray and floor
reading, and a render written over the picture it was meant to be compared with.

## A merge guard that runs after the push is a log, not a guard

On 28 Dec the leaf-head merge was pushed to `main` before `tools/merge_guard.py post` ran. The guard then
refused: one line in `world/farfield.gd` had gone, unaccounted for in the merge message. The line was the one
the fix replaces, the diff was 82 insertions and 1 deletion across four files, and nothing was lost - but the
order was still wrong, and the refusal arrived at a point where it could only be reported, not acted on.

`main` is shared. A guard that can only describe what already happened to it is a report. The order is:

1. build the merge commit locally (`git commit-tree`),
2. run the guard on `19f50a8..<merge>`,
3. push last, as the final line of the script.

If the guard refuses, do not push. Fix the merge message or the diff first. The push is never the step before
the check, and "the guard refused but the push had already gone" is not an acceptable outcome to report.

## Before believing a result, ask the tool where it read from

`git rebase main` printed "up to date" while `main` was a stale local ref, so the rebase was correct about a
question nobody asked. The same shape produced four other wrong readings in one night: a bare `CharacterBody3D`
plus `move_and_slide` (Godot, not this game), a ray fired at y 0 (the ground, not the door), a camera facing
away from the door it was meant to compare, and a downward ray used to look for a vertical sheet.

In each case the instrument returned a true answer to a different question. The habit that catches all five is
the same: before trusting a reading, name the source it read from and check that source is the one you meant.
Concretely, after a `git commit-tree` push, move the local ref (`git branch -f main <sha>`) so the next rebase
is answering about the branch that actually exists.

## The camera has to face the thing

The picture that exposed the 0.2399 m band above the East Town leaf was retaken after the fix. The recorded
camera for the kit-0 room, (269.96, 0.6, -100.6) yaw 0, faces the room's back wall at z -102.994; the door is
at z -99.086, behind it. At 1.51 m with a 70 degree vertical FOV the frame spans 0.6 +- 1.06 m, so a 2.1999
head sits above the top of the frame. That camera cannot photograph the gap it was asked about.

From the same spot with yaw PI, 3.51 m from the leaf, the frame spans y -1.86..3.06 and holds both the leaf's
top edge and the head. Measured on the saved frame: the lintel (127,116,93) meets the leaf (78,81,93) in a
single row at y 152-160, which is where a 2.1999 top projects (157). The old 1.9600 top would have projected to
y 201, and at y 200 the frame is leaf. The band is closed in the picture, not only in the rays.

## Every room measurement tonight bypassed the entry gate

`_prebuild_seamless` builds a lot's room in place directly. The game itself only does that for the lots in
`SEAMLESS_LOTS` - `{"G2", "G3", "G7"}` - because `lot_enterable()` is `facade_leaf(...) and room_inside`, and
`room_inside` is `SEAMLESS_LOTS.has(l.id)`, a rollout allowlist, not a geometric test.

So every number and every frame taken tonight on an East Town room describes something the game does not build
on the real path. The diagnostic line said "room not inside the building" for 37 of 40 lots, which names a
condition the code never evaluates, and that label is what sent the search the wrong way for an hour.

The rule from here: any probe that touches the rooms goes through the real entry path. If a probe must bypass
it, the probe says so on its first line, so whoever reads the number knows what the number is about.

## `--allow` is not the builder's to use

The merge guard has an `--allow <path>` flag for deletions named in the merge message. Using it once, correctly,
still opens a door: a guard that can be waived by the person it guards is advice, and a week later nobody can tell
a waiver that was justified from one that skipped a stop.

On 29 Dec it was used once - two lines of `world/district.gd` replaced, named in the merge message - and main
closed it anyway, because the correct fix is not restraint. The guard should read its accounting from the merge
message: if the message names the deleted lines, the guard passes them itself and needs no key.

Until that exists, the rule is: if the guard refuses, stop and ask main. Do not reword the merge message to get
past it. If the message is right and the guard refuses, the fault is in the guard - leave it refused and say so.

## Two gates for one question, and a list I measured the wrong one

East Town's houses already had a gate: `_et_open(kit)` in `farfield.gd`, which requires `spawn_proven` on the kit's
spec. All four fit kits have it, so all four are open and 84 door triggers are built (`far_field.et_enter_doors`).

I did not find that before adding `ET_ENTERABLE`, because I measured `m.get("doors")` - the district's list of 642 -
and concluded East Town had no door on the real path. Its doors live in a different list with almost the same name.
Two lists, one of them answering the question and one of them not.

`ET_ENTERABLE` was added and removed the same night. A second gate on a question that already has one is the same
disease this file keeps recording: two paths asking the same question with only one of them right.

The other half of the same night's error: the frame-mean test that said "outdoors visible" was comparing frames with
`far_field` hidden, and `far_field` carries the sky and its lighting, so every frame changes whether or not a wall is
missing. In kit 1, entered through the game's own door trigger, all four directions read as open by that test and all
four frames show walls - a solid brown wall, an interior wall with a bed and a table, a staircase with its railing.
A test that only isolates "outdoors" when the outdoors contributes nothing else is not a general test.

## One rule, not a list of mistakes

Everything wrong on the night of 28-29 December had the same shape, and it is worth one rule rather than eleven
entries: **what the player sees is the evidence, and every number must be asked what it describes before it becomes
a conclusion.**

The failures were all a number or an instrument answering a slightly different question than the one asked:

- a bare `CharacterBody3D` with `move_and_slide` - Godot, not this game's player;
- a ray fired at y 0 - the ground, not the door;
- a camera facing the back wall while the question was about the door;
- a downward ray used to look for a vertical sheet;
- an AABB containing a point, taken for a collider;
- `git rebase` on a stale ref, correctly reporting "up to date" about the wrong branch;
- `m.get("doors")` read for East Town, whose doors are in `far_field.et_enter_doors`;
- a frame-mean test whose control (hiding `far_field`) also removed the sky and its lighting, so every frame changed
  whether or not a wall was missing;
- a camera at y 0.6 over a floor at 0.500 - every visual judgement made from ankle height;
- a probe that called `_prebuild_seamless` and so measured a game the player never sees;
- a single load-time sample taken for a property of an asset.

The pictures settled what the numbers could not: sixteen frames, four houses, four directions each, walked into
through the game's own door triggers, show walls, ceilings, staircases, kitchens and windows - and no sky.

## A guard that cannot stop a push, twice

On 29 December the merge guard refused a merge twice and the push went out both times. The first was `--allow` used
by the builder; the second was a shell pipe:

```bash
if python3 tools/merge_guard.py post ... | tail -2; then git push ...; fi
```

`if` reads `tail`'s status, not the guard's. The guard said no; `tail` said yes; the push happened.

`pipefail` fixes that shape and not the next one. The order is now three separate steps with nothing between them:

```bash
python3 tools/merge_guard.py post ... ; guard=$?
[ "$guard" -eq 0 ] || exit 1
git push ...
```

and after every push, the remote `main` is compared with the sha that was expected and the result is printed. A
mismatch is not a warning, it is a stop, and it is said out loud. A guard before and a check after means one of them
catches a push that slipped past the other.

The general form, and it is the same rule as the rest of this file: anything that gates something else must read its
result from its own source, never from the last thing in the line.

## A light patch with a hard edge, kit 2

The white wedge in the kit-2 door view is on the wall, not on the floor: four rays through the frame, two inside the
wedge and two outside it, all meet `et_house_2_brick_dormer_v2_col` at z -99.233 with normal (0, 0, -1). The same
surface reads (251, 251, 249) inside the wedge and (147, 145, 131) outside it, with the transition inside one
20-pixel step. Same surface, different light: a hard-edged light pool, and its source is not established.


## A stale local main made a removal look like a return

`ET_ENTERABLE` was added once, as a gate for East Town, and removed once, the same night. It did not need to exist:
East Town already had a gate, `_et_open(kit)`, which requires `spawn_proven`, all four fit kits have it, and 84 door
triggers are built (`far_field.et_enter_doors`).

A later reading said it was back. It was not. The local `main` branch had been reset four commits behind the remote,
to a commit from before the removal, and a tree read from that branch still carried the const. `git ls-remote
origin refs/heads/main` said `c425096`; the local branch said an older sha. Reading the branch instead of the remote
turned a finished removal into a live regression, and the alarm was raised on it.

THE RULE THIS ADDS: a local `main` branch is not the truth, the remote is. Every claim about what main contains is
read from `origin/main` after a fetch, or from `git ls-remote`, and the sha goes in the same sentence as the claim.
This is the same family as the rest of this file - the instrument returned a local reference, and a local reference
is not the game.


## A render pair is not evidence until its own noise floor is measured

The kit-1 room shows a green card the player sees from inside, and the question was whether the shell's own eye-level
plate draws it. The test was a pair of frames - with the plate, and with its 25 triangles removed - from eight
headings at the room centre. Every pair differed, and that looked like an answer.

**Correction, 29 Dec 2026: the origin of that green card is not verified, and the item is closed.** No image of it exists
in the archive (zero image attachments in December), no build and no room was ever named for it, no GLB under
`assets/models` carries a green-named material or node, and the loaded kit-1 interior has 16 surfaces, none
green-dominant and none named green. Design does not have the frame or its date. So the sentence at the top of this
section is a report of what someone said they saw, not a fact about kit 1: read the rest of it as the rule about render
pairs it was written to be, and do not go looking for a green card in that room again unless the frame itself turns up.

It was not. Rendering the same geometry twice and comparing those two frames gave MORE differing pixels than
comparing with-plate against without-plate, at seven of eight headings. The noise grew with render order: 5,486
differing pixels at the first heading, 22,426 at the fourth. That is the world clock moving between passes, not
geometry changing.

THE RULE: no comparison of two renders in this game means anything until the clock is pinned, or until the pair is
run as A/B/A - render the thing, change it, render again, put it back, render again - with the noise floor (first
against third) measured and compared against the signal (first against second). When the noise wins, the answer is
NOT VERIFIED, and the honest sentence is that the instrument is blind to the thing being asked.

For a question about which surface is on screen, a ray through the pixel answers without a clock: it names the body
and the triangle it hits. Reach for the ray before reaching for a frame diff.


## Which harness results count: the treads, the slab edge, and the shell

The H1 climb harness (`tests/_h1climb.gd`) collides the room with a body of its own: one trimesh per interior mesh,
plus three slab boxes it places itself. The game's `_raw_build` (`interior.gd` 1807-2000) collides the same interior
mesh with the same call - `create_trimesh_collision()` - and then adds three things the harness does not: a trimesh
for the shell, a box for every one of her `boxes`, and level slabs built over the record's declared extent
(`x -2.84435..2.8444`, `z -2.26683..3.31464`) with the stairwell opening cut out (`x -2.84435..0.90565`,
`z 1.494..2.406`). The harness's own three slab boxes cut the same opening but run `z -5.60..5.00`.

So the two agree exactly on the stair treads: same mesh, same call, and the same rectangle cut out of the floor above
the flight. They disagree on three named things, and the disagreement is not a rounding error - it is geometry one
body has and the other does not.

THE LINE: a result that touches a tread is valid from the harness. A result that touches a slab edge, the stairwell
edge, or the shell is not valid from the harness, and it is measured in the game. H5's stop at 1.6253 is a tread
result and stands; anything about the top of the flight, the well edge or the shell does not.

This is not about one item. The harness stays in use, and this line is what says when to believe it.

What is still missing is not a re-run but a new harness: a trace that names the active collision shape per frame,
with a deliberate stop and resume, on the game's own bodies. No such trace exists, on v54 or any other mesh.


## A measurement must be built so it cannot mean anything but the thing being tested

Four readings on 29 December were each taken by an instrument that could have meant something else, and each was
caught only by asking what the number described.

1. THE CAMERA MUST BE THE ONE THAT RENDERS. A frame of the G3 shop showed the room as a rectangle with flat grey
   around it, which read as a room floating in a void. The camera was standing in the doorway, 0.52 m outside the
   room, so the rectangle was the door opening and the grey was the lot's inner front wall (`small_shop_col`, face
   161, 0.836 m away, normal (0, 0, -1), z -18.5601). The same room photographed from its own middle at the player's
   eye height fills the frame. Two frames of one room give opposite impressions; a picture has to say where it
   stood.

2. THE DIRECTION MUST COME FROM THE BASIS. `Camera3D.project_ray_normal()` did not return the direction of the
   camera that rendered the frame: on a camera made current and confirmed as the viewport's camera, it returned a
   direction with a constant y of 0.402 and a 45 degree yaw offset against that same camera's `-basis.z`. Rays built
   on it hit a horizontal plane at y 3.080 while the frame showed a vertical wall. `world/probe_ray.gd` builds the
   direction from the basis, asserts the camera renders, and prints both.

3. THE START POINT MUST BE EMPTY. A walk meant to test the kit-1 north wall began at the room centre, where the
   staircase stands: the body stopped after 10 frames, 0.24 m in and 3.1 m short of the wall, on
   `et_house_1_int_col`. It tested the staircase. The same walk from an empty point 0.9 m south of the wall stopped
   at 0.278 m from it - the capsule radius, 0.2679 - on `et_house_1_sand_shed_v2_col`, which is the wall.

4. A RAY IS NOT A SUBSTITUTE FOR THE BODY. The raw path made its room and shell colliders one-sided while the
   delivered path made them two-sided, so the two paths did not even agree with each other. One `_solid_mesh()` now
   builds both, both faces. That is consistency, and it did not close the gap that started this: after the change, a
   ray from the kit-1 room centre at eye height along (0.707, 0, 0.707) still travels 14 m with no hit, while the
   body stops on the north wall at x 273.5. So the miss was not the back faces - there is a gap at the room's
   north-east diagonal at eye height, in both meshes, and it is its own open item. Any conclusion about "is there a
   wall here" is confirmed by walking, not by a ray.

The four are one rule: an instrument is built so that the only thing it can report is the thing being asked about.

5. A SETTING IS NOT APPLIED BECAUSE IT IS WRITTEN. The delivered-room path set `backface_collision = true` on
   "every shape this creates" from the day it was written, and never set it once: `create_trimesh_collision()`
   puts the CollisionShape3D inside a StaticBody3D named "<mesh>_col", so a loop over the mesh's own children
   looked at the body and found no shape. Every collider measurement taken before 29 Dec therefore ran on a
   one-sided shape while the file said otherwise. `_solid_mesh()` reaches the shape with `find_children()` and
   sets it. The rule: a collider setting is confirmed by reading it back off the shape, not by reading the line
   that assigns it.

6. THE TOOL CAN BE THE BROKEN THING. On 30 Dec every `surface_get_arrays()` in a headless probe returned null under
   the dummy renderer (`Parameter "m" is null`, repeated per call), and the same world that loaded in 14 s that
   afternoon took over 50 s to build that evening, so three probes were killed before printing a line. A probe that
   prints nothing measured nothing; it does not measure "slow". The face match for the H5 landing was settled by
   reading `et_house_5_int.glb` directly in Python - accessors and bufferViews, no engine, no camera - which is now
   the first choice for any question about the asset's own geometry. The walk still needs the engine, so the tooling
   is an open item and blocks the next measurement round. The slow build has a second cause that costs a run every
   time: a NEW probe script makes Godot rescan and re-import the project, so the first run of a fresh `probe_*.gd`
   is killed before it prints, while the same script runs in 50 s on its second run. Import the script once, then run
   it; or write the code into a file that already exists. Same rule as the four above - a probe that prints nothing
   has not measured a slow run, it has measured nothing. Two figures that came out of the broken period are void:
   the 795 ms scene load measured in `/tmp/bt` (that tree had no imports, so it built a world with no shops) and any
   `surface_get_arrays` reading taken while the errors were being thrown.

7. CLEARANCE EQUALS CAPSULE HEIGHT, MARGIN ZERO. The H5 doorway is not blocked by a room the player cannot fit in: the
   player's head reaches world y 1.88 standing on the 0.50 threshold, so the body is 1.38 m tall, and the landing's
   underside is at mesh-local 1.64 over a 0.26 threshold - also 1.38 m. The margin is zero, and that is the whole
   fault: he catches the landing's near edge (timber, z -1.5814, y 1.6400..1.8200, contact normal local
   (0, -0.48, -0.88)) because there is no room to pass, not because a wall is in the wrong place. Any change to the
   player's height or to the room's lift reopens this, and the entry path passing under the landing is design's call:
   on 30 Dec design chose a walkable path beside the landing rather than raising it.

8. BUILD FROM A CLEAN WORKTREE, NOT THE WORKING ONE. On 31 Dec `--export-debug` from /workspace/alg/anime-life
   sat at 1-1.5% CPU in disk sleep for five minutes after "EditorSettings: Save OK!" and never printed another line,
   while a probe with `-s` in the same tree ran in 20 s. The same commit exported correctly from a fresh worktree with
   no `.godot`: the whole import ran (update_scene_groups 515/516, reimport: end) in 79 s and the export then failed
   only on a real configuration error, which is what a working toolchain should do. `--import` on the working tree
   hangs the same way, so the clean worktree is the default for building, not a fallback.

9. THE DUMMY RENDERER CANNOT IMPORT A MESH. `--headless` runs Godot's dummy renderer, where `mesh_get_surface_count`
   returns null. A warm import cache hides this completely - probes ran in 20 s all day on a tree that was already
   imported - but the moment an asset changes and a real import is needed, the run floods thousands of
   `Parameter "m" is null` errors a second and `.godot/imported` stays at zero: five minutes produced nothing. That is
   what blocked the cleared H5 room from being imported, not the file. Running under `xvfb-run -a` with a real
   renderer produces zero mesh errors, so imports and walks go through Xvfb, not `--headless`. The rule: a headless
   run that worked yesterday proves the cache was warm, not that headless can import.

10. BUILD IN /tmp, NOT IN /workspace. A recursive copy inside /workspace moved 491 files in 100 s, about five files a
   second, so a 7,500-file tree never existed before a run ended. `git clone --depth 1 --single-branch --branch main`
   into /tmp took 7-10 s for the whole repo, and the export then does its own import in ~72 s cold with no `--import`
   step. One cold import in three segfaults in Godot's font shaping; rerun the identical command and it picks up the
   warm cache. /workspace is the slow volume; nothing that needs to finish belongs there.

11. A PROBE THAT REACHES EXACTLY THE CONTACT DISTANCE REACHES NOTHING. The step-up found the face it was facing
    with a ray of `rad + 0.06` = 0.3279 m, which is exactly where the capsule would touch. But the capsule stops a
    `safe_margin` (0.008 m) short of touching, so the ray fell 8 mm short on every frame: on a lone 0.35 m step the
    body came to rest 0.3361 m from the face with `_dest_reason = "nohit"` for 179 of 180 frames and `_lifts` at 0.
    The player had never stepped up anything, anywhere - the landing at H5, East Town's apron and every kerb were one
    fault wearing different names. A probe must reach past where the body can actually stop, by the collision margin
    at least. The paired rule: any change here is proved by a flat-ground walk as well as a climb, because a step-up
    that reaches too far lets the player climb a 30 cm wall and no step test will show it.

12. A NEGATIVE FROM A PROBE THAT HAS NOT PROVEN IT CAN PRODUCE A POSITIVE IS NOT EVIDENCE. Three probes reported a
    confident negative on 1 January and in all three the world was fine and the instrument was not. They share one
    shape: each produced an absence - no asset, no stair, no support - and each was caught only because something
    else disagreed with it. An absence is the easiest thing for a broken probe to produce and the hardest to notice,
    so a probe that reports nothing must also report what it would have found if it had worked.

    (a) THE ASSET WAS NEVER LOADED. A .glb copied over the old one is not re-imported: Godot keeps serving the cached
    scene, so a swapped asset measures the one it replaced. The tell is two different assets returning identical
    results - treat that as a failure, not a finding. Fix: `rm -f .godot/imported/*<asset>*`, then
    `xvfb-run -a godot --headless --path . --import` (fast for one asset, and it may segfault on exit after writing
    the cache). And print `FileAccess.get_sha256()` of the source glb in every probe that loads one, so a run can
    never be ambiguous about what it measured. Measured: the committed shell returned 98 of 98 covered at the
    stairwell and the candidate returned the same 98 of 98 - impossible for two different assets - and once the cache
    was rebuilt the candidate returned 0 of 98.

    One day of this produced four of them in a row, and every time the instinct to blame the asset was wrong: the
    geometry was right and the instrument was not.

    (b) THE HARNESS AIMED AT A POINT THAT WAS NEVER THE STAIR FOOT. The climb harness walked at the route's first
    `leg_type == "stair"` sample, which is an entry endpoint on the side route, not the bottom of the flight. H5's
    climb "failed" for two runs against a target nobody intended to walk to. Ask what the point is, not what the
    field is called.

    (c) AN EDGE PRINT REPORTED NO SUPPORT UNDER A TREAD THAT WAS THERE. The fall trace printed `support -9.0000` at
    world (262.06, 6.2297, -102.62); the same ray at the same XZ from a fresh scene hit the tread at 6.0575, and so
    did the short form (6.5297 to 5.3297) and the long form (7.6000 to -0.5000), with identical mask, exclusions and
    body filter printed. The parameters were not the difference, so the difference is the moment of the cast, and
    that is still unexplained. Until it is, no claim rests on it.

13. A VALID DESTINATION AND NO LIFT, BECAUSE THE BODY WAS AIRBORNE FOR ONE FRAME. Measured on H5's upper east run
    on 1 January, on the candidate shell 327a4fde with room 1ceddf31, at the speed a keyboard player actually
    reaches. Written down before it is fixed, so the fix can be judged against the mechanism rather than against a
    symptom.

    THE MECHANISM. The flight's treads are all present and the loaded collider matches the source station for
    station (5.8175 local to Z 1.20, 6.005 from 1.25 to 1.50, 6.1925 from 1.55 to 1.80, floor two 6.38 from 1.85 at
    X 2.44). The body climbs the run at SPEED = 5.0 / 1.12 = 4.464 m/s - what `ui_up` gives, since the stick axis is
    binary and the pace curve returns SPEED at a deflection of 1.0 - and at local Z 1.263, the first frame over the
    next tread's footprint, its feet are 5.999 against a tread at 6.005: 0.006 m below the surface and airborne.
    On that frame the controller has already derived a good place to stand - `_dest_reason 'ok'`, `_last_rise
    0.1770`, `_last_dest_free true` - and takes no lift: `_lifts` stays 0 from that frame to the ground. `level` is
    `on_floor and floor_normal.angle_to(up) < LEVEL_MAX`, and `on_floor` is false, so the lift stands down. The body
    is past the edge by the time it is on a floor again, and it falls to the street.

    WHY IT LEAVES THE FLOOR AT ALL. `floor_snap_length` is already 0.45 * K = 0.402 m, but line 350 of player.gd
    sets it to zero whenever `jumped or velocity.y > 0.0` - and a step-up is what makes the body rise. So the snap
    cannot hold it: the airborne frame is produced by the step-up itself, not by a short snap.

    TWO FIXES TRIED, BOTH NEGATIVE, BOTH REVERTED. Relaxing `level` to accept a floor within 0.12 m below the feet
    changed nothing on the failing case (W4 still ends at feet 6.0307, W5 still ends on the street) because the arm
    test `test_move(...) && _is_step(hprobe)` is the next gate and an ankle probe cast forward while airborne passes
    over the edge instead of into it. Raising `floor_snap_length` cannot work either, for the reason above.

    WHAT IS LEFT, and it is structural: the arm test, or the zeroing condition on line 350. Line 350's comment
    records why the body is pushed down at -2.0 while blocked (alternate frames between +0.0059 and -0.0946 at a
    counter, ending 9.5 cm inside the floor) - whatever changes there must not undo that. Either change is proved by
    the same four cases: H5's east run at 4.464, H1's full round trip, the eight tower lots entering and exiting, and
    a kerb step-up so the 8 mm step-up fix does not regress. A stair that can be climbed but not descended is worse
    than the one we have.

## Ray the loaded scene before forming a view

Tonight the same question - what geometry is at the door - was answered three times in eighty minutes, and was wrong twice. Both wrong answers came from the same place: a conclusion about what geometry is present, drawn from reading code or counting triangles, instead of from the loaded scene.

- The first said the room's ground-floor front wall was generated by our own piers-and-header block, from reading `world/interior.gd:227-237`. That block never runs for an east town house: `build()` returns `_raw_build(spec)` at line 135, because every ET spec sets `raw` true.
- The second said the front wall was the mesh's, from the raw branch plus a count of 38 cut triangles. The 38 triangles are the doorway cut eating the genkan, a 25 mm entry detail - not a doorway cut through a wall.
- Both were plausible, both were stated to design, and both died to two minutes of rays: a downward profile along the threshold, and a horizontal set at five heights.

The rule: for any question about what geometry exists at a station - is there a wall, is there a floor, what body is it, where is its face - ray the loaded scene before forming a view, and never send a structural conclusion to design from a source read, a triangle count or a log line. A triangle count tells you how many triangles a predicate selected. It does not tell you what they are, or whether anything stands behind them.

The corollary that would have saved the evening: when two of our own artefacts disagree - a log saying raw, a code path saying piers - the disagreement is not a puzzle to be reasoned out, it is a missing measurement. Fire the probe.

Instruments, with their blind spots:

- **downward profile**: returns the nearest surface from above, so it reports the walking surface and cannot show what lies beneath it. Two surfaces within a couple of centimetres need the mesh to separate them.
- **horizontal rays**: pass over anything lower than the lowest height fired. Five rays at 0.3 to 1.9 above the floor said nothing about a 0.235 detail.
- **cut-count**: a predicate's output, not a description of the geometry. It is evidence that a rule selected triangles, never that a wall exists.

## A cut is per mesh, not per surface

`_cut_doorway` is called once per `MeshInstance3D` and loops every surface of it, rebuilding all of them into one output mesh. If any single triangle anywhere in that mesh is cut, `mi.mesh` is replaced with the rebuilt version - every surface, not the one the cut touched.

Two consequences, both measured on 1 Jan on `et_house_5_int`, whose five surfaces carry 966, 2922, 1224, 309 and 150 vertex colours:

- **A doorway cost a room its whole colour.** The rebuild copied normal and uv and dropped `ARRAY_COLOR`, so one cut triangle at the door left all five surfaces without the `COLOR_0` they take their colour from. The room rendered as a pale, washed-out field; the same camera after the fix shows wood, walls and floor. Fixed in `059a561`.
- **A doorway costs the whole mesh its rebuild.** All 1861 triangles of all five surfaces are rewritten whenever one triangle is cut, at every door. That is work done for nothing, and on a phone it is the kind of thing that becomes a stutter nobody can trace back to the cut.

So: the trigger is per mesh. Anyone adding a cut anywhere should assume it rewrites everything that mesh contains, and anything carried on those surfaces - colour, uv, normals - has to be carried by the rebuild or it is silently lost.

## A ray along a face cannot see the face

A ray fired along Z at exactly X 1.880 through the room's doorway reported **CLEAR at every height from 0.30 to 1.50 above the floor**, while a body of radius 0.2679 walking the same line was stopped 0.39 m outside the wall. Both instruments were right: there is a wall whose plane is **X 1.880** (Y 0.260 to 3.380, Z -2.414 to -1.581), and a ray travelling along Z at exactly that X runs **inside** the wall's own plane, so it grazes and passes through.

The rule: a ray proves what it crosses, never what lies along it. Any question about a face at a known plane has to be asked with a body - a capsule shape cast - or with a ray that crosses the plane at an angle. "Clear to a ray" and "clear to a player" are different measurements, and the difference is exactly the width of the thing you are asking about.

This is the same class as the other instrument failures in these notes: the tool answered a question, and the question was not the one being asked.

## A sweep that starts inside a shape reports clear

`PhysicsDirectSpaceState3D.cast_motion` on a capsule returned **safe 1.0000, unsafe 1.0000** for a 3.2 m sweep that crossed a face the same capsule overlaps when placed on it. The reason was the start position: the capsule at the sweep's origin already overlapped `et_house_5_int_col`, so the sweep reported no collision for the whole motion.

Measured on 2 Jan on the kit-4 room `et_house_5_int`, capsule radius 0.2679, height 1.5179, feet at room floor local Y 0.26, sweeping local Z from -2.30:

- X 1.545: start clear, sweep stops at local z -1.8187, named `et_house_5_int_col`.
- X 1.620: start overlaps `et_house_5_int_col`; sweep reports clear to the end.
- X 1.700: start overlaps `et_house_5_int_col` and `et_house_5_tall_rust_v2_col`; sweep reports clear.

An `intersect_shape` at the same positions reported the overlap at X 1.620 and 1.700 at z -1.70, -1.59 and -1.50, so the two tools disagreed on the same capsule at the same place - and neither was wrong.

The rule: before believing a clear `cast_motion`, check that the shape does not already overlap at its start (`intersect_shape` at the start transform). A clear sweep from inside a shape means nothing. The same caution covers a probe that teleports the player away: the room parks and its collider is disabled, so the world the probe then measures is not the world the player walks in.

## A plane slice manufactures a wall that is not there

Asked what stops a body at X 1.880, a triangle-area test that kept only triangles whose three vertices all sat within **+/-0.005** of the plane returned **15 triangles, 0.7491 m2** on the room mesh `et_house_5_int`. The same test at **+/-0.01** returned **17 triangles, 3.1273 m2** - the same wall, with 76% more area. The two missing triangles are the large near-coplanar face of the wall, whose vertices sit between X 1.870 and 1.890, so a slice tighter than their spread cuts them away and leaves a wall that looks like it is mostly missing.

Measured on 2 Jan, main `866ba12`, kit-5 room `et_house_5_int2/et_house_5_int`, every `MeshInstance3D` in the scene transformed to world and tested against the plane at world X 262.6200:

- **Drawn at the plane, +/-0.01:** `et_house_5_int` 17 tris / 3.1273 m2, `et_house_5_tall_rust` 8 tris / 0.6296 m2. Nothing else in the scene has a triangle on that plane.
- **The static body at the same plane:** 17 tris / 3.1273 m2, Y 0.2600 to 6.3800, Z -2.4137 to 3.3146 - the room mesh's three numbers exactly.
- **Whole mesh, both sides:** 1847 triangles and 576.7161 m2 drawn against 1847 triangles and 576.7175 m2 in the collider, extents identical to four decimals. The collider *is* that mesh; the 0.0014 m2 is float rounding over 1847 triangles.

The number that started the case - a 0.067 m clearance to a face "in collision and not in the drawing" - came from the tight slice. It was a tolerance artifact, and the face was in the drawing the whole time.

The rule: a plane slice answers "what crosses this plane", not "what is the face here". Tighten the tolerance and near-coplanar geometry disappears, so the instrument will report a wall with most of its area missing on any surface that is slightly tilted against the plane. When the question is what a surface is, compare the whole mesh against the whole collider - triangle count, area and extents - and use the plane only to find which mesh to compare.

This is the same family as the sweep that starts inside a shape and the ray that runs along a face: the instrument was asked a question it cannot answer confidently, and returned a confident answer.

## A recorded box is written in the room's frame, not the builder's

The east town rooms ship their collision boxes in the same data file as the mesh, in a `boxes` array, and the builder was placing each box at its recorded centre **in its own frame**. Those are not the same frame. Measured on 2 Jan, main `950f43c5`:

- house 2: the room mesh node `et_house_2_int` sits at world **y 0.2400**; the interior node that builds the boxes sits at **y 0.0000**. Offset 0.2400.
- The same reading on all four east town kinds - `et_house_1_int`, `et_house_2_int`, `et_house_4_int`, `et_house_5_int`: room mesh global y 0.2400, interior node 0.0000, offset 0.2400 on every one.

So every recorded box in those rooms was built **0.240 m below** the height its own record gives. `level1_landing_south_panel` is recorded at Y 1.820..2.920 and was built at 1.580..2.680: its bottom edge came out below a standing capsule's top, and a body entering house 2 stopped at local Z -1.520 with the genkan open behind it and nothing visible in the way.

The fix derives the offset from `inst.position.y`, the node the room is built under, so a room that moves again takes its boxes with it. Nothing is typed in.

Tower lots do not take this path and are not affected by it: `shells.spec_for()` hands the interior builder a layout spec plus `shell_asset` and no `boxes` array, so the recorded-box loop never runs for them.

**The rule:** a coordinate in a record is written in *some* frame, and building it in a different one is a silent, uniform error. Before placing recorded geometry, name the node whose frame the numbers were written in and place it there. 0.240 m is invisible in a plan view and decisive in a doorway - it is a third of a step, and it is enough to stop a body.

## Two more instrument and record traps from the same room

**A height taken from the player's origin is not a height above the floor.** In a probe written on 2 Jan, ray heights were cast at `lp.y + h - 0.759`, copied from a probe where the origin was the capsule's centre. On these rooms `lp.y` **is** the feet. The result was rays half a metre under the floor: `h 0.30` landed at room-local Y -0.197 and read clear, `h 0.90` landed at Y 0.403 inside the panel and read blocked. Both readings agreed with each other once the bad conversion was dropped, which is why the contradiction looked like geometry rather than arithmetic. Check any height against the floor before trusting it.

**A surface that reads below the floor may be a real surface.** The same probe found the support under the body at room-local 0.1600 while the body's origin read 0.262, and both readings looked impossible. They were both right: `genkan_note` in the room's own record says the entry floor is recessed to **0.160 across z -2.267..-1.067, 0.100 below the room floor at 0.260, nosing to z -1.097**, carried by walk surface `walk4`. A Japanese entry, recorded, and read as an instrument fault for an hour. Before calling a height conflict an instrument error, read the room's own genkan and sunken-band notes.

## A face no box records

House 2's mesh drew a face at local Z -1.2000 spanning X 0.9500..2.7500 from the room floor at 0.2600 up to 1.8200 - the level-1 landing panel's own face continued down to the floor - and **no box and no walk surface in the record covers it**. Every named box at that plane starts at Y 1.820 and goes up: `et_house_2_int_g1` (landing guard, 1.820..2.820), `level1_landing_south_panel` (1.820..2.920), `lin_z0` (2.920..3.380), `level1_well_guard_south` (3.380..4.380). The mesh closed the genkan of 21 doors with geometry the source does not account for, and a vestibule sweep from eight positions on four headings reached the room **0 times out of 32**.

The correction (Design's, reviewed 2 Jan) removes exactly the two lower triangles and leaves the four recorded elements at Y >= 1.820 untouched. The trim rule in `interior.gd` removes a triangle only when it lies in a recorded box's face plane, spans exactly that box's span there, has its top edge on the box's bottom edge, runs below it, and reaches the room floor - and it prints which box it matched. Applied to house 2 it takes exactly 2 triangles, both from `level1_landing_south_panel`: 1377 - 1 doorway cut - 2 = 1374.

**The rule:** a mesh that disagrees with its own record is not the record's fault by default, and it is not the mesh's fault by default either - but the disagreement is always worth the same question: which one is the source of truth for this room, and does anything in the record account for what is drawn?

## Search every record family before saying "unrecorded"

The trim above was withdrawn on 2 Jan, the same day it was merged, and the face was restored (PR #712, main `5aecb932`). The reason is a search failure, not a geometry failure.

`data/east_town_v293/et_house_2_int.json` carries three families of record for a room's solid geometry: `boxes`, `walk_surfaces`, and `clear_path.plan_obstructions`. The trim was argued and approved on a search of the first two only. The face at Z -1.2000, Y 0.2600..1.8200, X 0.9500..2.7500 is in the third: `clear_path.plan_obstructions[0]`, obstruction `under_stair_block`, footprint_x [0.95, 2.75], footprint_z [-1.2, -1.2], y_range [0.26, 1.82], note "closed under-stair volume, plan face at z -1.2000, solid from the main slab to a solid top at 1.8200 (tris 427/428, normal -z)". So the face is a designed closed volume, not a mesh artefact, and the trim removed a designed block.

The triangle numbers in that record are 0-based indices into the asset GLB's triangle list: asset triangles 427 and 428 are the two faces. The in-game mesh list is one lower (426, 427) because the doorway cut removes one triangle earlier in the list. Same vertices, same vertex order.

**The rule:** before concluding that geometry is unrecorded, search every record family in the room file, and list the families you searched in the conclusion itself. "I searched two of the three places it could be" is not "it is not recorded". The trim was merged on a statement that nothing recorded that face; it was recorded, in the family the search did not cover.

After the restoration, house 2's state is settled: the straight route is blocked by a designed closed under-stair volume, the west route is the intended way, and the west route is blocked by the table (gap 0.3857 m against a capsule diameter of 0.5358 m). House 2 opens when the table moves and not before.
