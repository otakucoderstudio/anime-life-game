# Doors that fade the player into a room 300 m away are closed until they have a leaf and a room

2026-12-11. Two sets, one rule: a front is enterable only when it has a leaf of its own and a room inside the building.
The front itself is untouched in both cases, so the street looks exactly as it did.

## Set 1: the 40 outer-ring shell fronts

Closed in #548, gated per lot in `world/shells.gd` by `lot_enterable()`, which is `facade_leaf()` (a leaf node of its own
in the facade, by shape not by name) AND the lot's own `room_inside`. Record: `docs/notes/shell-door-entry-2026-12-11/`.

## Set 2: the fourteen doors that are now in `world/main.gd CLOSED_DOORS`

Measured, not asserted. The door harness (`anime-life/tests/_doors.tscn`) walks to every enterable door in the world,
reads whether a leaf of any mechanism is at it, drives it, and reads whether the leaf opens and closes. Before this change
it found fourteen doors with no leaf of their own:

- no leaf within 1.50 m (6): home, library, barber, bookstore, electronics, clothing
- a leaf 1.65 to 2.21 m away that belongs to a neighbouring front (8): supermarket, boutique, metro, apartment_a,
  apartment_b, house_a, house_b, school

All fourteen were enterable and faded the player into a room built 300 m out on bare ground. Same rule as the 40: the
trigger goes, the front stays, and each door comes back by deleting its row from `CLOSED_DOORS` the day it has a leaf of
its own and a room inside the building.

After: `DOORS enterable=639 closed_until_leaf=14`, and the harness runs 639 doors, 639 open and close, 0 pending, exit 0.

## The harness reported a false positive, and it is written down on purpose

The first version of the harness copied each leaf's open fraction as a number when it built its table. `door_leaf` and
`far_leaf` keep that fraction in the record dictionary the driver updates every frame, so the harness watched a frozen 0
and reported nine doors stuck. One of them, the phone door at (10.70, 6.00), whose leaf sits 0.45 m away, was working the
whole time. #551 fixed `_state()` to read the record; the phone door passes and the other eight were genuinely failing.

An instrument that once reported a false positive and says so is worth more than one that has never been checked against a
known answer. Both of this harness's numbers came from runs with a positive control beside them.
