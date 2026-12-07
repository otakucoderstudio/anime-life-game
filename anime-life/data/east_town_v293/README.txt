EAST TOWN COLLIDERS v2.9.3 - the door and the stair opening given collision, the chest boxed where it now stands
Generated 2026-12-07 by Marwan's Instinct from the v2.9.2 set. Software only. NOT Blender, NOT Godot-tested.

WHAT CHANGED FROM v2.9.2
Boxes only. No walk row, no level, no stairs_runs entry, no kit assignment changed: the four rows are the v2.9.2 rows,
still one straight ramp each at the tread angle, 35.301 deg external and 34.249 deg internal.
  exterior, houses 1, 2 and 5:  8 -> 11 boxes each. Three new boxes close the opening that v2.9.3 cut through the shell:
                                a door header over the cut x 1.0606..1.9005, a stair header over x 1.9284..2.7961, and the
                                east pier between the two openings. The apron box stays.
  interior, house 1:           35 -> 32    house 2: 35 -> 31    house 5: 38 -> 34
  house 4:                     unchanged, 11 exterior and 24 interior
  total:                       167 -> 165 boxes
The three interior boxes that went in houses 1 and 2 are the old plinth box, which stood across the door opening below
0.9 and is gone now that the shell's plinth is cut. House 5 loses four: the same plinth box plus the one that closed the
stair's head.

THE CHEST, BOXED WHERE IT NOW STANDS
The chest moved to position A in the interiors. It is two boxes, and every one of its 24 triangles lies inside them with
a box-versus-mesh margin between 0 and 0.00003 on all six faces of both tiers:
  plinth  centre 2.15895 / 0.5100 / 2.97715   size 1.3709 / 0.5 / 0.6749
  upper   centre 2.15895 / 1.0850 / 3.02535   size 1.0771 / 0.65 / 0.4821

TWO HONEST NOTES
  - house 5's box b11 had its z trimmed to the inner wall face, so the stair foot no longer carries a box that reaches
    through the wall.
  - house 5's guard box b30 crosses the stair opening, and it is right to cross it: it is the guard on the far side of
    the shaft, and a guard that stopped at the opening's edge would leave the gap it exists to close. Recorded here so
    the next reader does not read it as an error.

FLOORS AND LEVELS
Floors come from levels_slab_top_y, never from boxes. levels_slab_top_y for et_house_5_int still lists 0.2 and 3.38
only; the upper level at 6.38 is deliberately absent pending a decision on what a room builder does with that list, and
6.02 is a soffit, not a floor, and must never appear in it. That gap is unchanged from v2.9.2 and still open.

BOX AND ROW COUNTS
  et_house_1_int 32 boxes, 1 row    et_house_2_int 31 boxes, 1 row    et_house_5_int 34 boxes, 2 rows
  et_house_4_int 24 boxes, 1 row
  exteriors: 11 boxes each for houses 1, 2, 4 and 5
  total 165 boxes, 4 rows, no row revised

FILES AND HASHES (sha256)
  colliders/et_house_1_int.json              1bf05aae2a0d616fd8e93734ed19b82645e854caeb5ce71f676ecc6dd50f2db2
  colliders/et_house_1_sand_shed_v2.json     d6622863601e09c96c1747195412442df483283664ce76543997cf9c645fbde2
  colliders/et_house_2_brick_dormer_v2.json  778d5c7eefa9629d7956ec0bc4e8a79912350418e7104009881bae9b6816b849
  colliders/et_house_2_int.json              ee17de1ab6c5827dc70032b8eb9e89eb2a013c39d65f9e9ca71692f45aa6a23a
  colliders/et_house_4_green_bungalow_v2.json 812fc016c5a4f68ac662479d82d5367a4ee5de2df70da5a3111d6943d55db3a2
  colliders/et_house_4_int.json              813175444babec69fdb009b9deac7be33ef272a236985c5bc5feb61ce71c0e33
  colliders/et_house_5_int.json              b221dc35631d5ac123d21595a0198433d7c2af95aa32270fafdc97f3fae88776
  colliders/et_house_5_tall_rust_v2.json     fc1adc812fb7dceb6e25af374c04b97c07d82b35b161b91c881341cc5aaa6873

EVIDENCE
  walk_rows.json and walk_check.json are the v2.9.2 files, unchanged, because no row changed. walk_check.json carries
  the 112 ray-cast samples. level1_proofs.json carries the capsule climb at 0.25 and at 0.1228 through the stair
  opening after the v2.9.3 porch cut, with the face named at every flag.
  Note on that climb: the test samples the capsule's axis 0.03 above the support, so at every tread it reports about
  0.005 against the next riser. That number is the foot's position, not a clearance. It is good for finding faces that
  are not part of the stair, and that is how the plinth, the bay window, the canopy and the porch balustrade were found.
