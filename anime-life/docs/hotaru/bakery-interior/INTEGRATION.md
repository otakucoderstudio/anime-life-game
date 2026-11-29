# Bakery interior v1
Pairs with ext_bakery_v3 (body 6.2 x 4.6 m, door at x=0). Inner room 5.8 x 4.2 x 3.1 m (file x +-2.9, z +-2.1), origin floor centre, entrance wall at file -Z, door opening 1.1 m at x = 0, open top. 1 GLB, 1 mesh, 1 material, 5,180 tris, 1 draw call (probed).
Contents: glass display counter with cakes and register, baker's table and brick oven behind (oven door glows at night), bread-basket shelves on the back wall, loaf racks on the west wall, round display table with baskets, small cafe table with 2 chairs, chalk boards (blank), hanging lamps (night glow), plants, mat.
Spawn: (0, 0, -1.5) facing +Z. Exit trigger: box 1.4 x 1.0 x 2.2 at (0, 1.1, -1.8).
Clearances: tightest 0.575 m between the counter front and the round display table (the door lane x -0.55..0.55 is free all the way to the counter). Counter end to cafe chair 0.6 m. colliders_bakery.json: 14 boxes, hand-written; the whole kitchen strip behind the counter is one keep-out box.
Limits: one pass plus renders, not walked in a live scene, floor reads greyer than planned after the shared colour grade, sign text blank, door 2.2 m (V2.0: 2.1 m).
