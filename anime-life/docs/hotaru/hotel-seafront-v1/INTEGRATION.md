# Package 1: hotel district + seafront (pass 1)
Self-made procedural, 1 mesh / 1 material each, vertex colours per prop.gdshader, origin centre-base, metres, Y-up.
Buildings face file -Z (the sea, north) at yaw 0. Windows glow at night via accent alpha 0.5.
| file | tris | size |
|---|---|---|
| hotel_a_tower | 3744 | 25.0 x 32.9 x 21.9 (w x h x d) |
| hotel_b_resort | 2640 | 31.0 x 21.1 x 23.0 (w x h x d) |
| hotel_c_ryokan | 1836 | 23.0 x 13.6 x 18.1 (w x h x d) |
| sea_beach_set | 240 | 9.2 x 2.9 x 6.9 (w x h x d) |
| sea_ferris_wheel | 1920 | 29.8 x 30.7 x 6 (w x h x d) |
| sea_lighthouse | 418 | 7.0 x 12.6 x 7.0 (w x h x d) |
| sea_night_stall | 376 | 2.9 x 2.9 x 2.1 (w x h x d) |
| sea_pier_40m | 1532 | 8 x 5.4 x 41.2 (w x h x d) |
| sea_shrine | 328 | 12 x 5.9 x 11.8 (w x h x d) |
| sea_torii | 144 | 8.4 x 5.7 x 0.9 (w x h x d) |
Hotel plots on map v6 are 20-28 m x 18 m: A tower fits 22 m, B resort fits 28 m (its beach terrace sticks out 6 m to the front), C ryokan fits 20 m. Mix them over H1..H6.
Pier: long axis is file Z, 40 m, chain several. Ferris wheel: wheel axis is file Z (spins about it if you split it later; currently static, one mesh). Torii/shrine/lighthouse/stall/beach set go on SEA1/SEA2/lighthouse/promenade slots.
Limits: doors and lobby glass are painted into the mesh (not openable), no interiors, hotel pools are flat colour, pass 1 only (wall variation comes from the shader). Lobby door is 3.6 m wide glass, not a 2.1 m door. Blender-only renders, not tested in Godot.
