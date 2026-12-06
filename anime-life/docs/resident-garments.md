# Resident garments: what can cross, and how to check for it

There is no clothing system. Nothing in the engine ramps a garment's weight against a body, nothing blends layers, and
there is no setting to tune. Each resident is one skinned mesh on a 52-bone rig with its own 1024 CLOTH atlas; every
garment layer - jacket, shirt, apron, coat - is vertices in that mesh with skin weights authored in Blender, and the toon
shader only recolours, it does not blend layers.

That means two stacked layers can cross exactly the way ShopWorker's did: the jacket ramped thigh weight from y 1.00 over
120 mm with a left/right split, the shirt from y 0.95 over 140 mm without one, and under the walk the left thigh swung
back far enough that the jacket front followed 37% at y 0.92 against the shirt's 11% and the shirt poked through. The
apron was the window that showed it, not the cause.

## The checklist, for any body with two stacked layers

1. **Phase sweep, not a spot check.** Sample the whole walk cycle, and include the phase where the thigh is furthest back.
   A single neutral frame proves nothing.
2. **Sweep the clip once at any rate, then sweep the transitions.** Playback rate does not change which poses exist.
   `actors/character.gd` sets one thing per frame, `ap.speed_scale = clampf(speed / authored, rate_min, rate_max)`, and
   that only rescales time: a walk at 0.76 visits the same poses as a walk at 1.0, later. What a single-clip sweep does
   miss is the crossfade - `_play()` calls `ap.play(clip, LOCO_BLEND)` with `LOCO_BLEND = 0.15` s, so for 0.15 s at every
   clip change two clips are mixed and that mixed pose set exists in neither clip alone. Sample idle to walk as well.
3. **At 3 m, from the side and three-quarter.** That is where a player sees it. A defect that only exists at inspection
   distance is not a defect; one that only exists at 3 m is the one that gets blamed on the player's graphics settings.
4. **Check the hem, not the garment.** What crosses is the surface under the layer, so the frame to look at is the one
   where the two hems are closest, not the one where the garment looks worst.

## Correction: the rate sweep was wrong, and here is why

The first version of this checklist told the reader to sweep at the rate the game plays (0.76 to 0.97 of the authored
speed) because "a sweep at 1.0 samples phases the game never shows". That is false, and Hotaru was right to dispute it.

Read from the code: `animate()` picks idle, walk or run by speed, `_play()` crossfades only when the clip name changes,
and the only rate is `ap.speed_scale`, a uniform time scale. Uniform time scaling does not add or remove poses; it moves
them in wall-clock. So the sweep at 1.0 samples exactly the phases the game shows, and a sweep at 0.76 samples the same
ones. The rate is not a variable in garment crossing.

Where the 0.76 to 0.97 comes from, since the number is still worth knowing: the walk clip's authored speed is 1.477273 m/s
(read from the asset's own metadata; the table in `character.gd` says 1.4 and the asset overrides it), residents walk at
1.12 to 1.44 m/s, and the ratio is clamped to 0.7 to 1.6. Inside that clamp the clamp never binds, and because the rate
is the ratio itself, the feet travel at exactly the body's world speed. Hip translation lives inside the clip and is never
scaled by code (`world/pedestrians.gd`), so the stride is the authored stride and the rate is what keeps it on the ground.
Sliding would only start outside the clamp.

So: sweep the whole cycle once, at 1.0 if that is convenient, and spend the frames you saved on the two transitions
(idle to walk, walk to idle) at the game's own 0.15 s blend.

## Known defect: ShopWorker apron against the trouser leg (installed in #458)

Measured by Hotaru on the final file: the trouser leg is in front of the apron panel in all 67 walk frames, worst 23.4%
of the apron footprint at frame 29. The wrap's four centre columns are pinned to the hips at zero thigh weight, which is
what keeps the overlap from opening, and it is also what lets the leg walk past the panel. The fix is Hotaru's and comes
in her next batch with the hand UV fix. Do not use the apron as a showcase image until then.

Overlap, corrected 2026-12-06 in her erratum: her minimum overlap is **65.4 mm**, not the 61.3 mm in the first note,
which carried a stray 0.937 factor. Her centre-line depth order of 1.87 mm is read at the vertex nearest the centre
only; a full-overlap check on the same panels reads -4.3 mm the other way. Both figures are hers, and the record copy
of the corrected notes is `docs/hotaru/resident-bodies-v1/00-final_notes.md`.

## Constraint: do not repack a CLOTH atlas until the hand UVs are fixed

All five residents have exactly 316 CLOTH vertices at UV (0,0): the hands. They are not pointed at the skin swatch. They
point at the atlas corner pixel, which is skin-coloured by accident (234/198/174, against a skin swatch of 227/192/168,
so the hands are 5 to 8 counts lighter than the rest of the skin on every body). Counts read from the five GLBs in
`assets/models/chars/`: OlderWoman, Salaryman, Shopper, ShopWorker and Student all show 316. One generator code path
builds them, so the fix is one batch in the generator, not five file edits.

Any repack, resample or change to the border fill changes the hand colour on every body. When the UVs are fixed the hands
will get slightly darker (the 5 to 8 counts); that is the fix working, not a new defect.

## Status

ShopWorker: fixed and re-checked. Salaryman, Shopper, Student: clean at 3 m. OlderWoman: checked before acceptance, coat
closed across five phases at 3 m plus eight at 4.6 m.
