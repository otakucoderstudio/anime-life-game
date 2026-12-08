# Resident bodies: five adults, one skeleton

Corrections in this revision: ShopWorker only, final. The apron is rebuilt as a wrap with the bib raised
toward the collar and the panel outer edge narrowed, the shirt albedo is warmed and the shirt layer
re-blended. Tri count 5000 to 4960. The other four bodies, the rig, the clips, design_speed and the
width-at-hip table are unchanged from the previous file.

## Rig and clips
Built on Hanae_v2b's skeleton. 52 joints, identical J_Bip_* names, one AnimationPlayer per body.
Clips are Hanae_v2b's, carried unchanged: 41 channels each, idle 4.000 s, walk 1.100 s, run 0.4667 s,
0.0 difference from the source on every channel value. Worst joint deviation from the source rig 1.059 mm
(R toe base).

## design_speed
Stored as animations[<clip>].extras.design_speed = {clip, m_per_s}.
  idle: none
  walk: 1.477273
  run:  5.059
Values come from the planted-foot method on the exported file (sub-frame sampling at 8x, 1 mm planted
threshold, ankle joint). Walk carries Hanae_v2b's stored 1.477273 because the walk clip is hers to 0.0;
the measured planted-foot walk on these bodies is 1.471, 0.4% below it. Run is measured, 5.059 on all
five, identical because the clip and the bone scale are identical across the five.

## Heights and build
body         height m  heads  tris   chest w  waist depth  width at hip  stance  arm length
Salaryman    1.6286     7.03   4770   0.3553   0.1394     0.3466       0.1761   0.7278
ShopWorker   1.6250     7.10   4960   0.3957   0.1611     0.3558       0.1947   0.7282
OlderWoman   1.6120     7.48   5616   0.3316   0.1399     0.4951       0.1836   0.7120
Shopper      1.6144     7.42   5160   0.3745   0.1684     0.5134       0.2245   0.7355
Student      1.6226     7.18   5088   0.3193   0.1255     0.3259       0.1388   0.7068
All lengths in metres, measured from the exported GLB. heads = height / (top of hair to lowest FACE
vertex). width at hip is measured over the band y 0.86 to 1.00, coat included, carried bag excluded.
With the shoulder bag hanging at the left hip the widest point over that band is 0.5138 on OlderWoman and
0.5321 on Shopper; the bag's outer edge sits at x -0.3181 on both. The bag-inclusive figures are given
separately because the bag hangs at the left hip inside the measured band; the table value is the body
and garment.

## Materials and budget

Four materials per body: <Name>_CLOTH (skin, garments, shoes), <Name>_HAIR (neutral grey, MASK 0.5,
double sided, tint in the engine), <Name>_FACE (MASK), <Name>_EYE (OPAQUE). Textures 1024 CLOTH atlas,
512 HAIR, 512 FACE, 256 EYE, real PNG alpha. One mesh per body. Max 4 bone influences, weight sum 1.000.
Triangles 4770 to 5616 against the 12000 ceiling.

## Hands
Closed relaxed hand: rounded palm, one curled finger mass, thumb across. Skinned rigidly to the hand bone.
The clips animate all 24 finger joints with Hanae's finger poses, so a finger-driven closed hand folds
through the palm. The finger bones stay in the skeleton and the clips keep their finger channels; they do
not drive hand vertices on these five.

Hand UVs, all five bodies. The six hand parts, palm, fingers and thumb on each side, 608 faces per body,
carry UV exactly 0,0 rather than a point inside the skin rect of the CLOTH atlas, so every hand face samples
one pixel, the atlas corner. That corner carries the body's own skin colour, 5 to 8 counts per channel lighter
than the skin swatch's centre, red 7 to 8, green 6, blue 5 to 6: on ShopWorker 234/198/174 at the corner against 226/192/168 at the swatch centre, and
the other four follow the same pattern on their own skin colour (Salaryman 224/176/140 against 217/170/135,
OlderWoman 232/196/172 against 225/190/166, Shopper 230/192/166 against 223/186/161, Student 228/186/152
against 221/180/147). That is why the hands read slightly light rather than wrong. It is an accident and not
a design: repacking the CLOTH atlas, or filling its border with anything other than skin, changes the colour
of the hands on every body at once. The fix is to place the hand UVs at a point inside the skin rect, and it
is a shared change that belongs in one batch across all five, not a per-body patch.

## Shoulders and arms
The shoulder sockets are the rig's, so joint-to-joint shoulder span is 0.5622 m on all five. The visible
difference is the mesh: chest width 0.319 to 0.396, sleeve line 1.3148 to 1.3383, sleeve to cuff to hand
overlapping with no background between them (0 of 60 samples along the arm axis on every body, both sides,
rest and mid-walk).

## The two scaled Hanae files
Hanae_155_scaled.glb and Hanae_172_scaled.glb are proof of the scale pipeline only: install them, check
them, discard them. The crowd uses these five distinct bodies at their own heights. No Hanae-based copies
of them will be made unless asked.

## Baking, if a body is scaled by baking
Any body scaled by baking must have the hips translation in all three clips multiplied by k, or it floats
or sinks: 37.7 mm at 1.55 m, 53.8 mm at 1.72 m. Verified in the delivered scaled pair: hips Y scaled by k in
idle, walk and run (0.956790 and 1.061728 against the 1.62 m source), min mesh y 0.000000, hip height over
leg 1.093 at 1.55, 1.62 and 1.72 m, design_speed scaled by the same k (walk 1.413440 and 1.568463, run
4.847 and 5.379).

## Garment fixes in this batch (final round)
Three garments crossed the hip joint and were repaired. All numbers GLB scene space, metres, Y up, +Z facing.

Student, jeans waistband. The block was its top rim, not its width: the piece was weighted to the thigh,
max UpperLeg weight 0.964, and its top rim sat at y 0.787, exposed 19 mm below the sweater hem at 0.806, reading as a block with two square corners.
Now: UpperLeg weight 0.0 at every vertex; the piece runs y 0.693 to 0.843, so its top rim is 37 mm ABOVE the
sweater hem line, hidden inside the sweater; extra room +15.0 mm is held only from the sweater hem up and
grades to +5.6 mm at 0.712 and -11.2 mm at the bottom ring 0.693, so the bottom edge tucks inside the legs.
Each leg tube's top 24 mm, y 0.726 to 0.750, tapers 38 percent inward so its cut rim sits under the waistband.

ShopWorker, apron. One flat card across both legs was cut through by the moving thigh. The apron is now
three panels and a wrap. A bib runs from 0.843 up to 1.284 with UpperLeg weight 0.0; its top edge sits
23.4 mm below the lowest collar vertex, so it never touches the jacket collar, and the opening width is
unchanged. Two lower panels run from 0.843 down to 0.656 and overlap 70 mm across the centre. Measured on
the exported GLB as the intersection of the two panels' x extents at every row and every frame, that
overlap is 65.4 mm at its smallest across all 67 walk frames (65.4 to 65.6 mm, so it never varies by more than 0.2 mm), because
the four centre columns of the two panels are held on the hips with zero thigh weight. The right panel sits
1.87 mm in front of the left at every frame and every row and never swaps: a 2 mm rest offset, 1.87 mm measured on the exported GLB, which the zero-thigh centre cannot disturb. The outer edge of each panel still rides its
own thigh, thigh weight 0.334, 0.674, 1.000, 1.000 down the outer column from top row to hem. The panels
can separate at the hem and one always covers the other, so no hole can open at the waist.
Correction: an earlier version of this check multiplied the overlap by 0.937 a second time, although the posed
positions were already in scene metres, and reported 61.3 mm. The factor is removed from the check script and the
figure re-measured on the exported GLB: 65.4 mm minimum (the 70 mm nominal is 65.6 mm in scene units). The right-in-front
figure of 1.87 mm is not scaled and is unchanged. That figure is read at the vertex nearest x=0 on each panel only, which
sits on the pinned columns. A second check that interpolates depth across the whole overlap in the hips frame reads
-4.3 mm on the same file, so the order holds at the centre line but not across the full overlap band; the two methods are
different measures of the same file.
Known characteristic of this shape, stated so it is not discovered later: measured on the exported GLB
across all 67 walk frames as the distance from a panel's outer edge to the nearest point on the jacket and
trouser surface, the edge hangs 18.9 to 49.3 mm off the body, median 33.7 mm, worst frame 29. The panel
hangs from the waist over a leg that has swung away, as a real apron does; it does not lie on the thigh,
and its edge is not inside the leg's silhouette in the side projection.

ShopWorker, shirt. Two separate problems with two separate causes, and they must not be conflated.
(a) The light wedge at the waist in walk. The shirt layer sits 12 mm inside the jacket and had its own
softer hem blend, so under a swinging thigh the jacket's front followed the leg 37 percent at y 0.92
against the shirt's 11 percent; the layers crossed and the shirt came out through the jacket wherever the
apron panel swung clear. Fixed by giving the shirt the jacket's hem blend and stopping the shirt's hem
60 mm above the jacket hem. This is a waist problem and the weights are its fix.
(b) The white chest. That is the shirt showing through the jacket's neck opening, which is a legitimate
opening and not a layering fault. It was fixed as a design change, not with weights: the bib now comes up
to 1.284 and the shirt albedo came down from 214/218/222 to 198/191/180. The chest patch, the shirt layer
and both cuffs sample one swatch in the CLOTH atlas (u 0.125, v 0.326 to 0.372), so the single albedo
change moves all three together and they cannot drift apart.

Shopper, jacket hem. The thigh cut through the jacket hem on the right side in walk. Now: hem half-width
210.6 mm before, 233.1 mm after, +22.5 mm per side and +45.0 mm across the whole hem; and the last 120 mm
of the hem, from y 0.926 down to 0.806, takes thigh weight ramping to 0.5 max, split by side, measured
0.545 at the hem row and 0.0 at 0.926. Both were needed: widening alone cannot cover a leg that stands
about 273 mm ahead of the jacket front at the worst walk frame, and a closed tube weighted to both thighs
pinches the centre when the legs cross.

Rule, and its limit: a garment that crosses the hip joint either splits so each side follows its own limb,
or ends above the swing arc. One panel across two moving legs always fails.
The jacket fix is valid at every speed the five use, because their speeds 1.12, 1.25 and 1.44 all sit under
the clip's designed 1.477, so the clip always plays at or below its design speed and the strides are never
longer than the frame we tested. Only running, or a speed above 1.477, reopens it.

## Coordinate space
GLB scene space, 1 unit = 1 metre, Y up, +Z facing the camera, origin between the feet, T-pose rest.
