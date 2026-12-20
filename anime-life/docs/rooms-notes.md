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

The cafe and the konbini still have a large faceted mass in the frame from the spot the player lands on walking in.
`/downloads/entry_cafe.png` (dark canopy hanging from the ceiling across the left) and `/downloads/entry_konbini.png`
(brown mass filling the frame).

It is **not** the zone scatter. `tests/_kids.gd` prints every child of main with instance id, name, class, child count and
position; the node the patch read named, `@Node3D@5356`, is at `(300, 0, 600)` with 33 children, which is a room slot. So
the mass is inside a room node, and the next read is one level down inside that room's children.

## The method that names a thing instead of guessing

1. **Photograph the room from where the player lands.** `tests/_roomcheck.gd` with `AL_KIND=<kind>`: three frames plus a
   list of every mesh in the room with its room-local centre and size.
2. **Hide one top-level node at a time and read a patch.** `tests/_roompatch.gd` with `AL_KIND=<kind>`: averages a box of
   pixels in the middle of the offending mass with each child of main hidden in turn. The node whose removal changes the
   patch is the one drawing it. This is how `Zones` was found: 0.195,0.240,0.135 became 0.463,0.415,0.359, the room's own
   wall.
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

* Two runs of the same code differ on 16.4% of pixels. Never diff frames across runs; toggle inside one run or compare data.
* Aim at the thing's own geometry, not a list index or a node origin.
* A magenta unshaded object that puts no pixels on screen is buried or occluded. That test comes before exposure theories.
* Report a failure as a failure with the numbers that ruled things out.
