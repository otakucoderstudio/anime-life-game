# Shop door walks, cut16 pair

Both walks use the real main.tscn, the real enter() path, the real player and the real
colliders, on the branch that carries design's rebuilt fit-outs (3408586 line). Each run
asserts its own start point and direction before quoting anything.

## H3 control, and the harness that produced the earlier H3 evidence

Harness `tests/_pierout.gd`, station P2 at x 2.0500, start z -3.6000, walking +Z:

- start asserted (2.0500, 0.2411, -3.6000), onfloor true, initial overlap 1 shape: the player
- 180 ticks, final (2.0501, 0.2476, 2.3320), travel 5.9320, reached_target true
- first contact the fit-out collider, second contact the floor

## H6 doorway from the street

Harness `tests/_h6door.gd` (a port of `_pierout.gd`), station x 2.0500, start z -3.6000,
walking +Z, on the shipped pair:

- `et_house_6_int.glb` 77460 B sha256 9b6b82818983c5a9dcabf5516e215b456353233366f5fc6cb2cec79ac3698538
- `et_house_6_corner_shop.glb` 44340 B sha256 036bbc7805ab1c9d5fefa5e3ced013f60b2ca7e2da4ad1e74c4507cc69c67ef2
- start asserted (2.0500, 0.2411, -3.6000), onfloor true, initial overlap 1 shape: the player
- 180 ticks, final (2.0504, 0.2401, 2.3046), travel 5.9045, reached_target true
- first contact `et_house_6_shop_int_col` at room (2.0504, 1.4930, 2.5819) normal (0, 0, -1)
- second contact `@StaticBody3D@5254` at room (2.0504, 0.2400, 2.3046) normal (0, 1, 0)

The two sit side by side on purpose: H6 was walked in the same tree, with the same
harness shape, as a known-good H3 case.

## The harness trap that cost a false finding

An earlier run of a different harness (`tests/_shopwalk.gd`) reported "ENTER FAILED,
interior null" for H6, and the same failure for an H3 control, which made the result
worthless rather than negative - the harness could not enter either house.

The H6 port then failed the same way for a different reason: `_pierout.gd` hardcodes
`ff._et_interior(2)`, which is H3's index. H6 is index 5 in farfield's `ET_INT` map. With
5 it enters and walks. Anyone hitting a null interior should check that index before
suspecting the shop.
