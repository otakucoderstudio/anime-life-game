# Rail / platform placement (from ext_station v3, map v4 row 9)
Station exterior origin (16.4, 0, -80.0), yaw +90 (front faces -X toward Main St). Local (lx, lz) -> world (16.4 + lz, -80 - lx).
- Platform slab (concrete, 11.0 x 1.5 m, top y=0.14, already in the exterior GLB): world x 20.4..21.9, z -85.5..-74.5. Yellow safety line at x = 21.8.
- Platform door (rear, 2.0 m wide) at world (20.4, 0, -80.0).
- Platform edge canopy columns at x = 22.2 (world), z = -85.0, -82.5, -80.0, -77.5, -75.0.
- Suggested track: single line, centre x = 23.9 (2.0 m from the platform edge), running N-S. Wheel centres at x = 23.9 +- 0.72. Rail top y = 0.0 at the track, so the platform is 0.14 m above the rail top (add a 0.3 m ballast bed, lower the track to y = -0.15 if the train must sit below the platform).
- Train stop: train centre at z = -80.0 (centred on the platform door). A metro car is 17.5 m, so it overhangs the 11 m platform by 3.25 m each end. Coupling gap 0.4 m between cars; train front facing NOT verified (v1 said +Z, which was wrong for cars: they face -Z). Check the coach mesh before relying on it.
- Corridor conflicts: the lot ends at x = 22.4, so track at x = 23.9 is outside the station lot. South of z = -74.6 the lane houses (L1/L2, x 20.7..29.5) block the corridor. North of z = -93.5 is Avenue 2 (asphalt z -106.5..-93.5). So the free stretch is z -93.5..-74.6 (18.9 m).
- Proposed fix: trains enter and leave through tunnel portals (berm) at z = -74.6 (south end) and z = -93.5 (north end), appearing only at the platform. I can build one portal-and-berm GLB (cheap) plus rails and a platform sign kit if she wants.
- Door mismatch to fix: the exterior v3 entrance is at local x = 0 (world (12.4..10.4, -80), front canopy to x=10.4), but interior_metro_station has its door at x = -3.0 on its -Z wall (map table interiors: metro door_x -3.0). Placed at the same origin they are 3 m apart. Easiest: on entering, spawn the player inside at the interior door x=-3 (world offset z = -77), or I rebuild the metro interior with the door at x=0 (cheap, tell me).
- Interior metro track pit (keep-out strip z +3..+6 in interior coords) is separate from the outdoor track; they are not connected geometry.
Not tested in a live scene.
