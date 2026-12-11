# The 40 shell fronts stop being enterable until each has a leaf and a room

2026-12-11. Read-only measurements first, then one change to the trigger supply. No mesh, no collider, no interior spec
and no asset was touched.

## What was true before this change

Measured in a running build (`anime-life/tests/_shellentry.tscn`), not read off a flag: the player stood at each of the
40 shell lots' door, the Open button appeared at 40 of 40, the button was pressed, and the player arrived inside at 40 of
40. So the fronts were enterable.

What the player actually got:

- the door they pressed is PAINTED into the tower's facade. The facade is a single-sided surface with no thickness, so
  there is no wall and no pocket: a sideways probe behind it finds nothing within 2.50 m in either direction, on all ten
  tower variants.
- the room they arrive in is built 300 m out on bare ground (`world/main.gd enter()`), with the district hidden and a
  street picture in the doorway. It is not inside the building.

`ready=false` in the installer's plan is not a statement about entry. It is `ResourceLoader.exists()` on a shell GLB
path that no file will fill, so it was never a condition on anything. Entry was never gated at all.

## What this change does

`world/shells.gd` gains one gate and `world/district.gd` consults it before it appends a lot's trigger to `doors`:

    func lot_enterable(e) -> bool:
        return facade_leaf(String(e.tower)) and bool(e.get("room_inside", false))

Both halves are things the world can actually have, not a file that has to arrive:

- `facade_leaf()` reads the tower model and answers true when it carries the door leaf as its own node: a separate mesh
  roughly 1.00 m wide, 1.95 m high and thin, standing on the floor. It reads a shape and a size, never a node name. The
  painted door today is part of the facade surface, merged into it, so there is no node and the answer is false. It
  becomes true the day a leaf node lands in the facade, with nothing to edit.
- `room_inside` is the lot's own fact: its room built where the lot stands, rather than on the 300 m shelf `main.gd`
  builds rooms on. The interior builder sets it when rooms are placed at the lot; nothing sets it today.

All 40 are held, and the log says why each one is: `held=40 (no leaf node 40, room not inside the building 40)`.

The test is known to work because it answers both ways in the same run (`anime-life/tests/_leafcheck.tscn`): true for
`inf_door_w100.glb` and `et_door_w100.glb`, which carry real leaf nodes, and false for all ten towers, which carry a
painted door.

The painted door stays in the tower mesh, so the street looks exactly as it did. What is gone is the trigger that
teleported the player through a picture.

## The measurement, both ways, in one run

`anime-life/tests/_shellgate.tscn`:

    SHELLS planned=40 with_asset=0 door_measured=40 enterable=0 held=40 (no leaf node 40, room not inside the building 40)
    SHELLGATE offered in m.doors=0 (the gate is on)
    SHELLGATE walked up to 0 shell doors: offered 0, entered 0
    SHELLGATE control: lot G1 trigger put back by hand -> offered 1, entered 1

The last line is the control: the same instrument, the same run, one lot's trigger pushed back into `m.doors` at
runtime. It still offers the button and still enters, so the zero above is the gate and not a broken test.

## What comes back, and when

Per lot, as it gets both: a leaf node of its own in the facade, and a room built inside the building rather than 300 m
out. Neither needs an edit to this gate: the leaf half flips when the node lands, the room half when the builder places
the room at the lot. Until then the front is a painted door with no entry, and the record says so here.

Not in scope, tracked separately: six single doors elsewhere with no leaf mechanism (one each of home, library, barber,
bookstore, electronics, clothing). They are not part of the shell kit and this change does not touch them.
