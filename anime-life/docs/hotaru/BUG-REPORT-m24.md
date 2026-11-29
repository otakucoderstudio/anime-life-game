# Anime Life m24 (70132e3): playtest bug report
**Build used:** run from source on Linux (Godot 4.3 stable, software GL under xvfb, 1152x648). NOT a Windows exe: the headless export did not finish the first asset import in my time limit (templates are installed, a Windows preset had to be added in a scratch copy). So frame times are not meaningful here; draw calls, prims and visuals are. Differences from the APK: the APK renders at 0.6 3D scale / 30 fps on mobile, this run does not, and the mobile-only code path was not exercised.
**Method:** scripted scenarios from main.gd (`shot street|night|doortest|top`), one screenshot each at frame 60. Not a full manual playthrough. Items marked (?) are suspicions, not confirmed.

| # | Sev | Area | Steps | Expected | Actual |
|---|---|---|---|---|---|
| 1 | High | Dialogue / Momo | Start, stand at (0,-6) after dark (`night`) | The cat Momo speaks with a cat/neutral portrait | The line "Momo (cat)" shows a laughing boy's portrait, with a choice popup (hug / feed) over the street. Wrong speaker face (night.png) |
| 2 | High | Draw calls | Street at spawn (`street`) | About 100 per view | 456 draws / 486k prims on the main street, 376 / 283k from the top view. Interiors are fine (cafe 55 draws / 78k prims). Street is 4x the stated budget |
| 3 | Medium | Cafe interior | Enter cafe (`doortest`) | Lit windows on both back-wall panels | The two big window panels are solid black. Looks like holes in the wall (doortest.png) |
| 4 | Medium | Outer city (`top`) | Overhead camera | Muted, readable blocks | Generated outer-city blocks are plain tall near-white boxes with no windows or detail, and blown out; the green ground is also very pale (top.png) |
| 5 | Low | Test flags | Run `shot street` etc. | Flag scenarios land in the game | Test scenarios stay behind the title screen (title_on) so every shot is the title screen. Dev-only, but it hides real state from automated checks. I patched it only in my scratch copy |
| 6 | Low | HUD (?) | `street` | Clean HUD | Empty rounded box at the right edge above the phone button, and a second empty bar at far right in the cafe shot. Looks like an empty toast/prompt panel left visible |
| 7 | Info | Colour | Cafe | Muted palette | Cafe still reads red/brown and saturated against konbini v2/v3 (consistent with the review of m24 findings) |

Not covered yet: full walk to every door, library/metro/class interiors, NPC dialogue trees, save/continue, districts, night/rain visual checks, performance on a real device. I will extend after the v3 rework if wanted.
Screenshots: street.png, night.png, doortest.png, top.png.
