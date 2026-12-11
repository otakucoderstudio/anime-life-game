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

`ready=false` in the installer's plan is not a statement about entry. It is `ResourceLoader.exists()` on the shell GLB
(`res://assets/models/shells/<shell>_<layout>.glb`), and none of those seven files exists yet. Entry was never gated on
it.

## What this change does

`world/shells.gd` gains one gate and `world/district.gd` consults it before it appends a lot's trigger to `doors`:

    const ENTER_OK := []      # lot ids whose shell front may be entered
    func lot_enterable(e) -> bool:
        return bool(e.get("ready", false)) and ENTER_OK.has(String(e.l.get("id", "")))

A lot is enterable when it has BOTH a real leaf (its shell GLB exists) and a room that is inside the building. Neither
exists for any lot today, so all 40 are held. The gate is per lot: a lot comes back by being named in `ENTER_OK`, which
is one line, and nothing else has to change.

The painted door stays in the tower mesh, so the street looks exactly as it did. What is gone is the trigger that
teleported the player through a picture.

## The measurement, both ways, in one run

`anime-life/tests/_shellgate.tscn`:

    SHELLS planned=40 with_asset=0 door_measured=40 enterable=0 held=40
    SHELLGATE offered in m.doors=0 (the gate is on)
    SHELLGATE walked up to 0 shell doors: offered 0, entered 0
    SHELLGATE control: lot G1 trigger put back by hand -> offered 1, entered 1

The last line is the control: the same instrument, the same run, one lot's trigger pushed back into `m.doors` at
runtime. It still offers the button and still enters, so the zero above is the gate and not a broken test.

## What comes back, and when

Per lot, as it gets both: a real leaf from Hotaru's shell kit, and a room built inside the building rather than 300 m
out. Until then the front is a painted door with no entry, and the record says so here.

Not in scope, tracked separately: six single doors elsewhere with no leaf mechanism (one each of home, library, barber,
bookstore, electronics, clothing). They are not part of the shell kit and this change does not touch them.
