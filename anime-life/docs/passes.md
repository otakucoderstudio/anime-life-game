# What is in the build, and the line that puts it there

Every pass that changes what the player sees, and the call site that reaches it from the game's own entry point. If a
pass is not in this table it is not in the build, whatever its tests say. Written after a module merged with nothing
calling it: the tests instantiated it themselves, so every test passed, every render looked right, and the game was
unchanged.

| pass | where it lives | reached from |
| --- | --- | --- |
| loose props (crate, basket) | assets + `world/props.gd` | `world/interior.gd` spawns `world/props.gd` per room; the GLBs load by path from `CRATE_GLB` / `BASKET_GLB` |
| ragdoll | `world/ragdoll.gd` | `world/pedestrians.gd` builds one per pedestrian |
| ragdoll trigger | `world/pedestrians.gd` `_knock_tick` | the pedestrian walk loop, every physics frame |
| cafe texture pass | `world/interior_tex.gd` | `world/interior.gd`, `kind == "cafe"`, after the shell exists; `AL_INTERIOR_TEX=0` off |
| cafe pool decals | `world/pool_decals.gd` | `world/interior.gd`, `kind == "cafe"`; `AL_POOLS=0` off |
| cafe lighting | `world/interior.gd` | the room's own light setup, `kind == "cafe"` |

## The one entry with no call site, on purpose

`tests/tiletest.gd` (#448) is a test and nothing else. It measured the projection, the seams and the floor colour, and
it was never meant to run in the build - the texture pass is the thing that shipped. If you are reading this table
looking for a call site for the tile test: there is not one, and that is correct.

## The check

`tests/wiring.gd` fails in two ways: a script in the game's own tree that nothing outside `tests/` mentions, and a room
that boots without the passes listed in it. Exit code 0 when wired, 1 when not. Any PR that adds a pass adds it to that
list in the same PR.
