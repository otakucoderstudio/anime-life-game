# Rooms: what is known, and how to find the next thing

Written 20 Dec 2026 for whoever picks this up. Everything here was measured; nothing here is a guess that survived
unmeasured.

## The room row

Fade rooms are built in a row, one slot per room kind:

    slot origin = (300 + 40 * kind_index, 0, 600)

`kind_index` comes from `main.kind_idx`, assigned in the order rooms are first entered, so **a room's world position is not
stable between launches**. The save restores the player's place *inside* the room, not a world coordinate, and that is why.
Never compare a saved world position across launches.

The row sits over the west zone's ground, beach and sea.

## What was found in the row, and fixed

* **The outer zones were drawn inside every fade room.** `main.enter()` hid `District` and `FarField` and not `Zones` (the
  zone ground, beach and sea). A slab of olive terrain stood inside the phone shop from the floor to the ceiling. Fixed:
  `Zones` is hidden on entry and restored in `exit_interior()`. `tests/_zonecheck.gd` proves the round trip.

## What is still open

The cafe and the konbini had a large faceted mass in the frame from the spot the player lands on walking in. **It was a
person.** A resident standing on the room's own spawn point, which is the same point the player lands on, so the camera came
in inside his body. At the konbini the shop worker's box spanned x 0.41..1.93 and z -2.48..-2.15 and the camera landed at
(1.17, 1.43, -2.29); in the cafe it was the dark canopy with the vertical stripes. Fixed: `enter()` clears a 1.2 m circle
around the landing point, stepping anyone in the room's own subtree 1.6 m sideways along the room's width, clamped inside the
walls. `tests/_landing.gd` measures it: nearest person 1.60 m after entry.

**A patch proves what covers that patch, not what covers the frame.** The patch box sat left of centre, where the wall behind
the resident was, so hiding the kit changed the patch and hiding the resident did not, and the kit was accused wrongly for a
whole session. When a patch and a frame disagree, move the box.

Still open: check that a person moved by `_clear_landing` is not left behind a shelf or facing a wall in any shop, and
whether the room builder swaps or tints the kit's materials for the room palette (the cafe moved when its wall and palette
materials were hidden, which may be nothing more than the wall behind a person).

## The method that names a thing instead of guessing

1. **Photograph the room from where the player lands.** `tests/_roomcheck.gd` with `AL_KIND=<kind>`: three frames plus a
   list of every mesh in the room with its room-local centre and size.
2. **Hide one top-level node at a time and read a patch.** `tests/_roompatch.gd` with `AL_KIND=<kind>`: averages a box of
   pixels in the middle of the offending mass with each child of main hidden in turn. The node whose removal changes the
   patch is the one drawing it. This is how `Zones` was found: 0.195,0.240,0.135 became 0.463,0.415,0.359, the room's own
   wall. `tests/_roomkids.gd` and `tests/_roommeshpatch.gd` do the same read one and two levels deeper. **And remember what
   the patch cannot tell you:** it names what covers that box, not what covers the frame. The box must sit on the thing you
   are asking about.
3. **Read an auto-named node back as a name.** `tests/_kids.gd` maps `@Node3D@5356` to its position, class and child count.
4. **Clear the kit before blaming it.** `tests/_roomshot.gd` with `AL_MODEL=res://...glb` photographs a room's model on its
   own. `interior_phone_v141` has no green in it at all, which is how the room was cleared and the terrain convicted.
5. **Crop before reading text in a small frame.** PIL is available in the workspace box. Nine-pixel Arabic reads as reversed
   at full size and correctly at 3x. `tests/_bidi.gd` photographs one bubble twice in one run and prints the label's basis.

## Running anything

    HOME=/tmp/freshN AL_HOUR=13 /tmp/Godot_v4.3-stable_linux.x86_64 --headless --path anime-life --script res://tests/X.gd

Rendering needs a display:

    xvfb-run -a --server-args="-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path anime-life --script res://tests/X.gd

`user://` is `HOME`-dependent, so a fresh `HOME` is a fresh profile. Never pipe Godot's output through `head`: the SIGPIPE
kills the process before it prints the lines you wanted.

## The rules that cost the most to learn

* **A .glb is not what the game loads.** Godot serves a model through an imported `.scn` keyed to the source file's hash.
  Replace the GLB and leave the previous `.scn` in `.godot/imported` and every load returns the OLD mesh while every check
  still passes: on H1 v54 the first climb run after the swap came back 11 passed, 0 failed, against the mesh that was
  already in the tree. The defence is to ask the loader what it actually read. `tests/_h1mesh.gd` prints the loaded
  scene's surface count, triangle count and AABB, and those numbers are compared with the file meant to ship (v54: 6
  surfaces, 1,491 triangles, AABB pos -2.844, 0.200, -2.414 size 5.689, 5.820, 5.748; the mesh it replaced: 11 and
  1,513). `AL_GLB_RAW=1` on `_h1climb.gd` and `_h1mesh.gd` builds the scene straight out of the GLB with GLTFDocument, so
  a walk can be tied to the bytes in the tree without waiting for a project reimport. This sits next to "a patch proves
  what covers that patch, not what covers the frame": both are a check that answers the question next to the one asked.
* **An offset is not a proof, and the family you did not move is the proof.** H1's collider rows were cut on a mesh 22
  triangles larger than the one that ships, so the stair families moved by exactly -22 and the gate re-proved every row on
  the mesh (the named triangle covers the probe's x and z, its plane is the row's height, its normal faces the way the row
  needs): 60 tread checks and 112 edge checks, 0 failures. The headroom rows were already passing and live in an earlier
  primitive. Shifting them too broke 19 of them - so they were put back, and their passing is the control that the shift
  was measured rather than blanket. A file-wide -22 would have shipped 19 new failures and read like a fix.
* **The identity rule applies to the worktree the evidence was made in.** A branch cut from a stale remote-tracking ref
  gated the PREVIOUS mesh and reported a plausible failure list for it; what caught it was the gate's own header - 11
  primitives and 1,513 triangles against the 6 and 1,491 that were meant to be under test. Before trusting a number, name
  the file it is about and prove the file: digest, byte count, triangle count, every time. Three separate failures in one
  day had this shape - an import cache serving the old mesh, a patch instrument proving a patch and not a frame, and a
  collider whose ids belonged to a file that never shipped - and in all three the evidence was measuring something
  adjacent to the claim.
* **A collider is not a pixel.** A ray through a bright column in the frame met a collider on a 45 degree face, which read
  as an answer - "it is that corner". Hiding the node drew no change, and the collider was a hit in the physics world, not
  the thing painting the screen. Locate with the ray, then name with the pixel: hide the node and read the patch, paint a
  material magenta and read the colour, and if neither moves, the answer is not a node at all. On H1 the column turned out
  to be in the baked frame and absent unbaked, which is a question no hide test can ask.
* **A MultiMesh's mesh AABB sits at its own origin, not where the instances are.** Two scene scans for "what draws the East
  Town houses" came back with the player's contact blob and nothing else, because both read each MultiMeshInstance3D's
  `global_transform * mesh.get_aabb()` - which is the mesh's box at the node origin, while the street full of houses lives
  in the instance transforms. The houses are `Main/FarField/Houses_<x>_<y>_et_<n>`, MultiMeshInstance3D, 7.00 x 4.81 /
  7.81 / 11.01 x 8.00, with one instance per lot. Any scan that has to see instanced geometry must walk
  `multimesh.get_instance_transform(i)` and test each instance's origin; testing the mesh AABB will report an empty street
  and a clean result.
* **Contact darkening under East Town: tried twice, dropped, and why.** The character blob's recipe (radial gradient plane,
  unshaded, BLEND_MODE_MUL, no depth write - actors/character.gd) instanced per house reads as a stain: a radial ring on a
  7 x 8 footprint is an ellipse, so it cuts the corners and runs diagonally across the pavement, and at the near camera it
  showed as a dark wedge with a hard inner edge on the kerb. Four wall bands with a linear gradient - the right shape, dark
  at the wall and fading outward - measured weaker than the ring (0.26% of pixels moving at the near camera, 0.76% at a
  player's standing distance, against 2.16% and 3.04%) and left a black patch at one house, so the per-wall placement is
  not landing where the footprint says it should. Neither pair passed the test that matters: cover the two frames and see
  if you can tell which one has the pass on. It is dropped until the light model underneath changes; the frames are
  /downloads/contact_wide_near.png, contact_wide_far.png, pair_far_left.png and band2_far.png.
* **A test that asserts the old behaviour is worse than no test.** The fly clamp has been in the tree and working - feet held
  at fly_wall_top - 1.7 * K = 38.4821, the horizontal inset 0.3 * K within 0.4 mm of the capsule radius, the bounds read
  from Zones.bounds() over data/zones_v3.json - and tests/mapfly.gd kept asserting the pre-clamp ceiling (|y - 40.0| <= 0.5,
  then y >= 45.0). So the suite was red, and the red line was read as "the fly can leave the world" for a week while the
  clamp held. A fix that leaves its test asserting the thing it replaced turns a green change into a defect report. When a
  behaviour changes on purpose, the assertion changes in the same commit.
* Two runs of the same code differ on 16.4% of pixels. Never diff frames across runs; toggle inside one run or compare data.
* Aim at the thing's own geometry, not a list index or a node origin.
* A magenta unshaded object that puts no pixels on screen is buried or occluded. That test comes before exposure theories.
* Report a failure as a failure with the numbers that ruled things out.

* **The houses do not model stairs the same way, and one of them is a ramp.** Measured 21 Dec 2026 while H5 would not
  climb: with a body placed on its own route's tread at y 1.430 and walked up, H1 reports a floor normal of
  (0.66, 0.75, 0) - a 35 degree slope - and walks to the top without a single lift, while H2 and H5 report discrete
  treads and climb them one riser at a time. So H1's visual staircase is a ramp collider underneath, which is a
  legitimate technique and probably the right one for a game, but it means H1 cannot be used as the control for "a
  tread stair is walkable here": a slope cannot fail the way a tread fails. The honest state of the entry work is that
  H2 proves a body can climb discrete treads, H1 proves a body can walk a ramp, H4 proves a body can walk a floor, and
  H5 is the only house asked to climb discrete treads and failed. If design intends treads everywhere, then H1's ramp
  hides a problem rather than solving one, and every tread stair in the tree needs the climb's depth probe to work.
* **Flush risers are the norm; the only nosing in the tree belongs to the house that walks.** tools/flight_riser_survey.py
  reads every tread in every interior and pairs it with the riser rising off it: H1 15 of 15 flush, H3 2 of 2 flush, H5
  26 of 26 flush, H6 one tread with a 0.02 overhang, and H2 the only 0.03 nosing - on its top tread. So a flush riser is
  not the anomaly and a flush stair is walkable here, which is why a 3 cm mesh change to H5 would have been the wrong fix
  on the wrong house. Run the survey before blaming a tread detail.

* **There are three different stairs among the houses we have walked, and only one of them takes a step.** Measured 21 Dec 2026:
  - **H1** is a 35 degree ramp with a visual staircase over it. A body placed on it reports floor normal (0.66, 0.75, 0)
    and walks to the top without a single lift. So "H1 climbs 15 of 15 treads" is true of the route and false of the
    mechanism: a slope cannot fail the way a tread fails, and H1 is not a control for tread stairs.
  - **H5** is discrete treads with a ramp between them. A body placed clear stands flat at 1.4310 on the tread
    (normal (0, 1, 0)) at z 0.3082, and on a 28.5 degree slope (normal (0, 0.879, 0.478)) at z 0.4582, with vertical
    risers (normal (0, 0, 1)) at z 0.0332. A body walking this flight walks the ramp until it meets a tread edge, and
    then the climb takes over.
  - **H2** is discrete treads with a riser and a nosing, and among the stairs that have actually been walked it is the
    only one where a body takes a step: tread by tread, with the step-up doing the work and zero lifts. H3 and H6 carry
    treads that the riser survey read but that no walk has been run on, so they are not part of that claim either way.
  Two consequences. The first is that any claim of the form "the house walks" has to say which of the three it is,
  because the three fail differently. The second is that the climb's arithmetic has only ever been exercised on H2's
  treads and H5's hybrid; a fix for it has to keep H2's step, H1's ramp and a flat floor all working, or it trades one
  broken stair for another.

* **The destination test does not look at the band it is stepping through, and H5 is the case where that may not
  hold.** `_dest_free` in player/player.gd tests a capsule that starts at the destination floor plus the rise plus
  STEP_CLEAR, and says so in its own words: "below that line is the step being climbed, and the body's own slide
  resolves it". That is a documented assumption, not an oversight, and it governs every step in the game.
  H5 is the case that questions it. Its landing is a slab 0.1800 thick between y 1.6400 and 1.8200, so the slab's
  **underside is a continuous sheet 0.0150 above the top tread**, spanning the full stair width (x 1.0444..2.8444,
  z -1.5814..-0.2668, prim 1 tris 352 and 353, normal (0, -1, 0)). That sheet sits inside the band `_dest_free`
  deliberately refuses to examine.
  What is established: the sheet is the only surface in that band on H5, and **H2 has nothing like it** - the same
  query over H2's top tread returns six faces, every one a 0.054 x 0.060 m sliver at the rail line, and no sheet.
  What is NOT established: that the body ever touched it. No recorded contact position sits near y 1.6400 or behind
  the riser plane, and at the arming position the capsule's bottom sphere cannot reach the sheet's edge (at y 1.6400
  its horizontal reach is 0.0616 m from a centre at 1.9008, against an edge 0.2668 m away). So this is an open
  question with a measured candidate, not a conclusion, and closing it needs contact positions from the stall.
* **A contact carries a normal and a shape index, never a triangle: cast back along the normal to name the face.**
  A slide collision hands back a position, a normal and a collider; it does not say which triangle you are standing on, and
  three descriptions of H5's stall were wrong for exactly that reason. Cast a second ray from `hit.position - normal * 0.30`
  to `hit.position - normal * 0.001`, excluding the body's own rid, and the result carries `face_index`. On H5's nosing
  contact that returned triangle 663, collider instance 431979772692, which is the tread's front edge and not the riser
  behind it. The blind spot is the start point: a 0.30 m cast back from a face the body is pressed into can begin inside
  the collider and come back empty (`face_index` -1), so the face is then named by its normal, its distance and its
  collider id, and the row must say which of the two it is.
* **The climb's forward rate is not what fails the step, and the trims say so before anything is built.** Measured with
  `tests/_armwhere.gd` (branch `armwhere`), every arm logs the face it armed on, the run and rise it derived, and what a
  forward cap at the face would trim: H2's working step run 0.5300 / rise 0.1884 (ratio 2.813) would be trimmed 0.2680;
  H5's failing step run 0.3073 / rise 0.1884 (ratio 1.631) would be trimmed 0.0442; H1's working stair run 0.2641 /
  rise 0.1909 (ratio 1.384) would be trimmed 0.004. The failing case's ratio sits between two working cases and the cap
  binds hardest on the step that already works. On H5 the capsule is already at the face when the climb arms - face_d
  0.2631 against a capsule radius of 0.2679 - so the body travels 0.191 forward into the riser while rising 0.186 and
  stops 0.002 below the tread top, its centre 0.0721 short of the face plane and the capsule 0.196 past it. What fails
  last is the last 2 mm of rise with the capsule's bottom wedged under the nosing, which no cap on forward travel reaches.
* **A control's name is not what it walks.** The control labelled "H1's ramp" walks H1's staircase: the route samples on
  that stretch rise 0.195 every 0.25 m in x, and all eleven arms are on vertical faces (normal (1,0,0), 90.0 deg off up,
  one collider). A premise that says "the ramp arms eleven times" is then a premise about stairs, and any answer built on
  it is an answer about stairs. Read the route the control walks before reasoning from its label.
* **The last millimetres of a climb are the hard ones, and the arrival scaling is what starves them.** H5's failing
  step, contact set per frame (`tests/_climbtail.gd`): the capsule's bottom rides the tread's front edge and the
  contact normal rotates from (0,0.32,0.95) - 71.3 deg off vertical - to (0,0.97,0.26) at 15.1 deg over nine frames.
  At 15.1 the surface is inside `floor_max_angle`, the solver treats it as a floor and holds the body, and the climb's
  own arrival scaling gives the final frame `climb_v = rem/dt = 0.002/0.0167 = 0.12 m/s` to land exactly on the tread
  top. 0.12 m/s does not beat a held contact; one frame earlier the climb's rate was 1.77 m/s and the body rose
  0.0296. So "pushed up into the nosing" and "not rising" are both true, in that order, and the trade is the one the
  code comment at that line already records: keep the full rate for the final frame and the body clears the edge and
  sits about 0.03 in the air for a few ticks.
* **H1's route is a staircase, and the 35 degree reading was an edge contact.** Twenty downward rays along H1's route
  hit flat treads at exactly their route heights (0.260, 0.455, 0.650 ... 3.185), normal 0.0 deg off up, 20 flat and 0
  sloped; the walk reads a floor normal over 5 deg on 11 of 150 frames, worst 47.5, and every one of them is the body
  standing on a tread's edge - the first nine frames after a placement (47.1 decaying smoothly to 9.7 as the capsule
  settles onto the tread) and two frames at the top. A body walking a ramp collider would read that ramp's angle for
  the whole run. The instrument's blind spot, stated: a downward ray sees the topmost surface, so a ramp collider
  hidden UNDER the treads is invisible to the survey; the walk's own floor normal is the check for that, and it reads
  flat. Design was told H1 is a ramp under a staircase and that is not what the body walks.
* **A control built in a room with furniture is not the control.** The 1.20 m wall test places the body at a fixed
  point in H5's ground floor; the body settled at y 0.6801, 0.42 above the floor, so it stood on furniture and the
  five arms it counted are a 0.20 rise at the wall's foot (rise 0.1999, face_d 0.263), not the wall. The wall face
  itself is refused before any climb exists - 0.78 rise against the 0.22 indoor cap - so no climb rule ever applies to
  it. Build a control in an empty room, or place it from a ray to the floor rather than to a remembered coordinate.
* **Every wrong turn in the H5 investigation was one number used where a different one was meant.** In one sentence,
  because it explains the whole day: intent speed where achieved speed was meant, a shape index where a face was meant,
  a sample count where a step count was meant, a control coordinate where a floor was meant, a stale rise where a live
  climb was meant. Spelled out, each one is the same mistake in a different coat. The climb's vertical is `h * rise/hyp`
  where `h` is the walk intent, which reaches 4.464 m/s at full stick whether or not the body ever moves, so a blocked
  body arrives at the top of its climb carrying a rate set by a speed it never achieved. `get_slide_collision` hands back
  a shape index and a normal, never a face, and three descriptions of the stall were wrong until a ray cast back along
  the normal named the triangle. A harness that printed "6 samples" was read as "6 steps" and a flight that walked was
  reported as broken. A wall control placed at a remembered coordinate put the body 0.42 above the floor on furniture,
  so five "arms at a 1.20 m wall" were five arms at a 0.20 step, and the fix that control rejected was rejected by
  something that could not judge it. `_last_rise` outlived the climb that set it and was read as evidence of a climb
  still happening, when the gate that actually held the lift was `level` and the body stood on a 15.1 degree contact.
  The rule that follows: before believing a number, say out loud which thing it measures, and check that this is the
  thing the question is about.
* **The bob was measured and rejected, with the numbers, so it does not get rediscovered.** The climb scales its
  vertical by the player's INTENT speed: `climb_v = h.length() * rise / hyp`, and `h` reaches 4.464 m/s at full stick and
  7.589 at run whether or not the body is moving, so a body blocked against a riser arrives at the top of its climb
  carrying a rate set by a speed it never achieved. The final-frame scaling (`climb_v = rem / dt`) was the only thing
  between the player and that number. Removing it does make H5's failing step take - peak 1.6500 against a 1.6250 tread
  top, settling onto the tread in 4 frames, centre inside the footprint - and it costs this: on H1's eleven steps at full
  stick it adds 33 mm above every tread top, settling over 4 frames; at half stick 5 to 10 mm; on H2's landing step 7.5 mm
  at every speed. And it does not repair H5 at half stick at all, where the body still ends 1.6 mm short on the nosing.
  So it is a bounce on every step of every staircase in three houses to repair one join in one of them, and not even at
  every speed. Rejected on that. If H5 is ever revisited, start here: it is a body standing on the nose of a tread
  because the climb's rate overshoots, on a contact the controller reads as a slope (15.1 deg against LEVEL_MAX 10) and
  refuses to step from - the lift and the re-arm both live behind that `level` check.
* **The door record already carried the approach, and two invented ones failed first.** Sweeping East Town's doors
  needed a place for the body to stand in front of each one. A fixed offset from the door point (the one the old
  pavement instrument used) put 44 of 84 bodies on the wrong side of their door. A sixteen-direction ground sample
  that picked the biggest drop put all 84 there. What works is the record's own field: every door carries `ret`, the
  spot the player is returned to when they come out, so `ret - p` is that door's outward normal and `ret` is where a
  player stands in front of it. Two invented approaches, one field that was there all along.
* **East Town has 84 enterable door records and a player can walk into 62 of them; the other 22 are all house 1, and
  the body stops against a wall where the doorway should be.** With the same approach from `ret`, et_house_4's body
  enters at frame 33 at 0.53 m from the door point; et_house_1's walks to 0.31 m and stops dead for the rest of the
  run against a StaticBody3D face (normal (0,0,1)) 0.58 m in front of it. `ret` is not at fault - it is on the pavement
  at -0.050, 1.90 m out, identical to house 4's. One warning about the sweep's own output: its "kerb" column is an
  artifact, because a downward ray at the door point hits the facade at 5.500 in both houses, so the difference it
  printed was a wall and not a kerb. Do not quote that column.
* **East Town's doors exist and open; they were built without bodies, and the code says so.** `_bake_et_doors` in
  world/farfield.gd loads et_door_w100.glb, splits it into frame and leaf, merges the frame into each shell and keeps the
  leaf as its own mesh; the leaf is then one MultiMesh per kit whose instances slide `ET_LEAF_SLIDE = 0.85` m in local x
  when the player is within about 3.2 m (distance squared under 10), eased in and out in `_process`. A player walking up
  to an East Town door today sees it slide open. What the leaf has no form of is a body: it is a MultiMeshInstance3D moved
  by instance transform, so a shut leaf cannot stop anyone. main.gd's comment - "the shut leaf blocks because the leaf body
  blocks" - was written for the seamless lots and never implemented on this path. So "fifty-four doorways with no door" is
  the wrong story and it is the stale one: we built the doors, we made them open, and we forgot their bodies. The wiring
  that follows is deliberately one number with two consumers - the collider is placed from `lo[i]`, the same slide value
  the instance transform is built from, so the mesh and the body cannot drift apart. Anything that computes the collider's
  position from anything else has already started the drift.
