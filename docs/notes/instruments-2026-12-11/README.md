# Three instruments that could not see their own assumption

2026-12-11. Written down because each one reported a clean number while measuring the wrong thing, and the number was
believed until something independent disagreed.

## 1. The door harness read a frozen copy of the value it was watching

`tests/_doors.tscn` built its table by copying each leaf's open fraction as a number. `door_leaf` and `far_leaf` keep that
fraction in the record dictionary the driver updates every frame, so the harness watched a copy that never changed and
reported nine doors stuck. One of them, the phone door at (10.70, 6.00) with its leaf 0.45 m away, was working the whole
time. Fixed in #551: `_state()` reads the record.

## 2. The H1B rail check looked for house 1's names on house 2's geometry

"rail coverage at walker mid height, north run" scans x -2.84..1.25 at z 2.378 and counts only boxes whose id contains
"rail". House 1 names its rails `et_house_1_int_rail_south_<x>`; house 2 names them `rA_01`..`rA_21` and `rB_..`. On the H2
record the filter matched nothing, the scan found no rail anywhere, and it reported the first six positions as uncovered.
The geometry was fine. The check was asking a house-1 question of a house-2 file.

## 3. A proof that shares its origin with its placement cannot detect a wrong origin

The stoop's registration proof printed "lateral offset from the door line 0.0000 m" and the piece was about 0.9 m to one
side of the doorway. It printed zero because it measured the piece against the same point the piece was placed from: a
zero there means "the piece is where I put it", not "the piece is where it belongs". The render, from a different origin,
was the only thing that disagreed.

**The rule, in one sentence: an instrument must derive what it checks from something other than the thing it is checking,
or its pass means nothing.**

## How each was caught

Not by re-reading the code. Each was caught by an independent method disagreeing in the same run: a live read against a
copied one, a probe run against the mesh's own names, a render against a printed bound. That is why every measurement in
this family now carries a known-answer control beside it - `inf_door_w100` for the opening detector, the informal and east
town kit doors for the leaf-node test, a lot's trigger put back by hand for the entry gate, the two-door comparison for
the door harness.
