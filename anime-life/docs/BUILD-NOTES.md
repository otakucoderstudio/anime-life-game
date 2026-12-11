# Build notes

Small things that cost someone an hour once.

## `project.godot` shows up modified after an export, and nothing is wrong

Godot rewrites `project.godot` when it runs an export and drops any key whose value equals the engine default - for this project that is `display/window/size/viewport_width=1152`, `viewport_height=648` and `handheld/orientation=0`, all of which are Godot's defaults - so the file comes back shorter after every build with no setting actually lost (the runtime values are identical either way). Keep it out of commits; it is not a real change.

## Release builds

Branch from `release/apk-m5`, export with:

```
godot --path . --export-debug "Android" /path/to/anime-life.apk
```

Debug-signed, uploaded as a pre-release, sent by hand. Record the commit the build came from in the release notes, so the build can be matched to a tree afterwards.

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
