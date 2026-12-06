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
2. **At the rate the game plays, not the rate Blender previews.** The residents' walk speeds are all under the clip's own
   design speed of 1.477 m/s, so the walk plays at rate 0.76 to 0.97. The extremes move with the playback rate: a sweep at
   1.0 samples phases the game never shows and misses the ones it does.
3. **At 3 m, from the side and three-quarter.** That is where a player sees it. A defect that only exists at inspection
   distance is not a defect; one that only exists at 3 m is the one that gets blamed on the player's graphics settings.
4. **Check the hem, not the garment.** What crosses is the surface under the layer, so the frame to look at is the one
   where the two hems are closest, not the one where the garment looks worst.

## Status

ShopWorker: fixed and re-checked. Salaryman, Shopper, Student: clean at 3 m. OlderWoman: checked before acceptance, coat
closed across five phases at 3 m plus eight at 4.6 m.
