# Anime Life 2 (clean rebuild)

Fresh Godot 4.3 project, same game. Phase 0: foundation and performance budget.
- `core/perf.gd`: overlay (fps, worst frame, draw calls, triangles, objects) and a 10 s test.
- `bench/`: street built from the Hotaru kit with Load / Shadows / Pixels switches.
- `assets/`: all delivered Hotaru packs, merged (newest version wins). Credits in `assets/CREDITS_hotaru.txt` (third-party, use within this game only).
Phone performance is unmeasured until a device reports numbers from the overlay.

Phase 2: home ground floor (one mesh, one draw call) + front-door walk-out to the street, and walk back in at the gate.
Phase 2b: interior wall + furniture collision built from the mesh itself (vertical faces 0.2-2.2 m). Known gaps: no front door model in the doorway, house exterior box collider is a guess.
World plan: places (cafe, konbini, library, metro, shops...) are added one at a time as separate scenes after the street is proven on the phone.

Phase 2c: front door model (opens when you are near), stairs to the upper floor (fade + swap of floor mesh, upstairs spawn point is a guess), toon character shader with leg/arm swing.
Gaps: stair door leaf is carved out of collision so she can walk through it; stairs are a trigger at the first step, not a walkable ramp; upper-floor layout and collision not yet checked room by room.

Phase 2d: upper floor now has real wall collision (it was missing: the mesh offset was ignored), stairwell hole in the floor, rail at the stair top, outer walls. Corridor and the large east room verified reachable by a collision flood-fill; the lower-right bedroom was not fully verified.

Phase 3a: greybox konbini (scenes/place.gd, boxes + shared materials, about 40 draws desktop counter) entered from a green marker on the right side of the street (core/game.gd PLACES table), exit door returns to the street. Placeholder until the real interior model arrives.

Phase 3b: Hotaru shops batch 1 (8 exteriors with LODs) and civilian vehicles batch 2 (bus, SUV, microbus with LODs) added under assets/models. The real konbini exterior replaces the green marker on the street; its door is the trigger into the greybox interior. SUV and microbus join the parked cars, a bus is parked at the far end. Other shops are in the assets but not placed yet.

## apk-r8
Street now holds all 8 Hotaru shop exteriors (only konbini and school have enterable interiors), the school building with a classroom interior (door carved from collision), bus and vehicles.
