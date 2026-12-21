# How a house gets from a design cut to a player walking up it

Written 21 Dec 2026, after H1 v54, for whoever picks up house two with none of that day in their head. Every step below
was run on H1 v54 and every number in it was measured; where a step has a trap, the trap is written next to it because
each one cost somebody a wrong answer.

**1. Name the file before you trust anything about it.** Digest, byte count and triangle count, read from the bytes you
were given and compared with what design said she sent: H1 v54 is 7ebad8b6..., 182,492 bytes, 6 primitives, 1,491
triangles. If the digest does not match, stop - nothing downstream is worth measuring. Then install it at
`assets/models/easttown/interiors/<kit>.glb` and check the *tree* file again, because a branch cut from a stale ref once
gated the previous mesh and produced a perfectly plausible failure list for it.

**2. Make the loader prove which mesh it read.** Godot loads a `.glb` through an imported `.scn` keyed to the source
hash; replace the GLB and leave the old `.scn` behind and every load returns the PREVIOUS mesh while every check still
passes - H1's first climb run after the swap came back 11 passed against the old mesh. `tests/_h1mesh.gd` asks the loader
what it actually read (surface count, triangle count, AABB: 6, 1,491, pos -2.844, 0.200, -2.414). `AL_GLB_RAW=1` on
`_h1climb.gd` and `_h1mesh.gd` builds the scene straight from the GLB with GLTFDocument when the import cache is behind.

**3. Gate the collider against that mesh.** `tools/collider_gate.py --glb=MESH --json=SPEC`. The spec's own identity block
(mesh_sha256, bytes, triangles, geometry_sha256) must name the mesh that ships; H1's did not - it was cut on a file 22
triangles larger - so the probe rows were re-cut: tread and edge families shift by -22 because they sit after the
triangles that went away, and the gate then re-proves every row on the mesh itself. Leave one family you did NOT move as
the control: on H1 the headroom rows were already right, and shifting them too would have shipped 19 new failures and
read like a fix. `geometry_sha256` is recomputed with the file's own recipe (per primitive, POSITION bytes then index
bytes, each length-prefixed as u64 little-endian).

**4. Walk it with the real controller, from the foot of each leg.** `tests/_h1climb.tscn` (a scene, not `--script`:
player.gd needs the scene tree). Every stair leg starts from the foot of its own tread, the negative controls (a 0.50
ledge, a 0.86 wall, a 1.20 wall) must block, and the run must reach the top tread, turn both ways, come back down, and
take the step OFF the landing onto the upper floor. On H1 that last step was the one nobody had walked: landing 3.1931 to
floor 3.3874, rise 0.1943, lifts 0. A house you climb into and cannot stand up in is not enterable.

**5. Closure only where there are rows, and never accept a zero.** `tools/closure_check.py SPEC GLB` (positional). It
reads `walk_surfaces`; when a spec has none it now builds rows from `tread_table` and exits 2 saying UNPROVEN. Note what
it can and cannot judge: it asks whether a closed solid sits under a surface, and a stair tread is a slice of one
continuous flight, so tread rows come back OPEN by construction. For H1 closure is UNPROVEN and that is the honest
state; the walk is the evidence a player cares about.

**6. Bake, and make the bake move pixels.** `tools/bake_interior_ao.gd` with `--sha=<the digest>` (it refuses to read a
vertex otherwise) and `--out=res://assets/models/easttown/interiors/<kit>.ao` - the path `world/interior_ao.gd` reads,
not the path in the tool's own header example, which once produced a byte-identical frame that was scored as a pass.
Acceptance is a pair shot in one session with the bake present and then absent (`tests/_h1bakecheck.gd`): H1 came out
909,109 of 921,600 pixels differing, mean absolute delta 52.9 per channel. Zero difference fails the bake.

**Known open on H1:** a bright vertical column at room-local x 2.81, z 0.55 in the baked frame and absent unbaked. Ruled
out by measurement: geometry by node (none of 186 visible instances moves it when hidden), materials by colour (a magenta
override paints it, so a mesh surface draws it), and the occlusion channel (COLOR_0 alpha forced to 1.0 leaves the pixels
identical). The remaining suspect is the baked material path. It is cosmetic.

## Standing instruction from design: the sheet setting stays off

Recorded 21 Dec 2026, from design, and it applies to every future interior export rather than to one house: the optional
sheet setting stays **off by default**, and no case-by-case approval is needed before exporting without it.

Her reason, in her terms: the 0.502 vertex alpha on the H2 sheet matches the East Town glazing marker, so extra geometry
above a ceiling is a thing to avoid exporting even when no view shows it. That is consistent with what the bake found
independently - the H2 sheet's 72 vertices at exactly 0.502 form a flat 4.53 x 3.26 m panel above the level-1 ceiling,
and no view from a place a player can stand shows it.

Two limits on this note, and both are easy to over-read later:

1. **The setting's identifier is not confirmed.** This records a decision, not a flag: no identifier is named here, and
   nothing in the project config was changed. Whoever wires it up finds the name in the export code and quotes it with
   the path before it goes anywhere near a config file.
2. **It is not confirmed that this setting produced the H2 sheet.** The decision is a standing rule for future exports.
   It is not a finding about the cause of the sheet that shipped, and it must not be written up as one.

## Standing rule from design: house stairs are discrete flat treads with vertical risers

Recorded 21 Dec 2026, from design, for **future houses only**. It **supersedes and withdraws** the ramp rule recorded
earlier the same afternoon. That rule is not paused, not an option and not a fallback: it is replaced, and anything that
reads it as current is reading a superseded record. Nothing in a shipped house is changed by this rule either.

The rule:

- A house stair is **discrete flat treads with vertical risers**. Treads are flat, risers are vertical, and the
  collision is the same shape the eye sees.
- **Slabs, landings and intermediate platforms stay flat.**
- **Two joins are checked at the ends of every flight**: the floor to the first tread, and the last tread to the
  landing. A route that walks proves the treads can work; it does not prove either end join passes, so both are checked
  by name on every flight.
- If a particular stair cannot meet the rule, it comes back to design. It is not switched locally.

The check she set for the first house built this way: **whether the feet look right against the visible noses**,
especially at the two end joins. That is a visual check on the player's feet, not a collision check, and it belongs in
the same pass as the room pictures.

**Why it changed, in one line, because it is the reason we got it wrong: we told her her treads were unclimbable, and
they are not.** H2 walks its step on flat treads with a nosing, and H1's route is flat treads with 0.195 risers - twenty
downward rays along it hit flat treads at exactly their route heights, and the 35 degree floor normal we reported was the
body standing on a tread's edge, not a ramp. The ramp was a solution to a problem that did not exist, and design has
withdrawn it on that evidence.

Two things this does not mean, both worth writing down because both are easy to over-read:

1. It is not a finding about the houses that exist, and it is not a licence to change them. H5's geometry stays held:
   design will not change its collider unless we identify a geometry cause, which means **H5's climb defect is ours**
   and stays ours. The rule is for the next house built, not for a retrofit of this one.
2. Design has recorded the H1 correction on her side: the climb passed, the sampled flight contact was consistent with a
   slope, and **zero lifts did not prove discrete step-ups**. The separate landing-to-floor step stands as its own
   result, and she explicitly did not accept any claim that the capsule diameter rules out discrete treads. That is the
   same reading the withdrawal rests on, so the two records agree rather than one correcting the other.
