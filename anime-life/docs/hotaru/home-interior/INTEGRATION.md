# Home interior v3 (player house), spec for integration
Replaces the home v2 ground/upper GLBs and the v1 stairs overlay (the old stairs layout does not match this). Pairs with ext_home_v3 (body 9.0 x 6.4 m, front faces -Z at yaw 0).

## Files (each = 1 mesh, 1 material, 1 draw call, probed)
- interior_home_ground_v3.glb: 4,196 tris. Living room, kitchen/dining, genkan (entrance), WC, bath, stairs (solid treads). Dollhouse, no ceiling.
- interior_home_upper_v3.glb: 1,540 tris. Floor slab with stairwell hole, landing, closet room, outer walls. Dollhouse, no ceiling. Show only when the player is upstairs.
- Bedroom: use the existing home_bedroom_large_{girl,boy}_v3.glb (1 mesh each, 2 draw calls with the upper floor in total). Placement: rotation.y = +90 deg, position (1.65, 2.84, 0), same origin as the other home GLBs. Its door then faces west onto the landing.
- colliders_home_v3.json: 39 boxes ground, 15 upper, 16 bedroom (already transformed to house coords). Hand-written from the layout.

## Frame
All home GLBs share one origin = footprint centre, file coords, Y up, front (street, door) = -Z. Inner room 8.6 x 6.0 m (x -4.3..4.3, z -3.0..3.0). Ground floor top y=0.025. Upper floor top y=2.84 (storey height 2.8). Walls 2.6 m high above each floor.
If you place the house at the lot: origin (16.75, 0, -64.0), yaw +90 (map v4 row 10). Street door at world (9.72, -64.0).

## Door and spawn
- Front door opening: x -0.55..0.55 (1.1 m wide, centre x = 0) in the front wall z = -3.0, 2.1 m frame. Matches the exterior door x=0.
- Indoor spawn after entering: (0, 0.025, -2.3), facing +Z.
- Exit trigger (Area3D): box 1.4 x 1.0 x 2.2 at (0, 1.1, -2.6).

## Stairs (between floors)
- Straight flight in the left (west) column, x -4.3..-3.3 (1.0 m wide), 12 risers of 0.2346 m, tread 0.22 m, rise 0.025 -> 2.84. Foot at z=-1.3, top at z=+1.34, climbing toward +Z (steep, about 47 deg). Use a scripted climb, not walk physics.
- Handrail on the east side, included in the mesh.
- Trigger A (ground, next to the stairs): Area3D 1.0 x 1.0 centre (-3.0, 0.025, -0.8). Action: tween the player (-3.8, 0.025, -1.2) -> (-3.8, 2.84, 1.34) over 1.2 s, then place at (-3.8, 2.84, 1.9) facing +Z, swap visible floor.
- Trigger B (upstairs, stair top): Area3D 1.0 x 1.0 centre (-3.8, 2.84, 1.9). Action: reverse; place at (-3.0, 0.025, -0.8).
- The foot has only 0.3 m in front of it (WC wall), so the stairs are entered from the east side. Stairwell hole upstairs: x -4.3..-3.3, z -1.34..1.3, railed on two sides.
- Dollhouse: when upstairs show upper floor + bedroom, hide or fade nothing on ground; when downstairs hide the upper floor + bedroom.

## Rooms (ground, x/z in file coords)
Genkan x -1.3..1.3, z -3..-1.8 (stone tile, step at z=-1.8, shoe cabinet, bench). WC x -4.3..-3.3, z -3..-1.6, doorway z -2.8..-1.9 on its east wall. Bath x 1.3..4.3, z -3..-1.5, doorway x 1.6..2.5 on z=-1.5. Living room centre (sofa, TV, bookcase, armchair). Kitchen along the back wall z +2.65, dining table at (-1.0, 1.9).
Upper: landing x -4.3..-1.0 (full depth), closet room x -3.3..-1.0, z -3..-1, doorway x -2.9..-2.0 on z=-1.0. Bedroom door at (-1.0, 2.84, 0), 1.1 m wide.

## Clearances
Tightest ground gaps: armchair to dining table 0.55 m (not on the main path), sofa to coffee table 0.55 m (seating gap), table to stove unit 0.1 m (kitchen pocket, reach it from the east). Genkan to living: 1.55 m. Main walking lanes are 0.8 m or more. Landing 3.3 m wide. Check in game.

## Honest limits
Two build passes plus render checks, not walked in a live scene. Glass is solid colour. Doors in the partitions are open doorways with frames (no leaves) except the front door and the bedroom leaf. The door heights are 2.1 m (matches V2.0). Ground floor plan was not checked against any original design doc for the house (none held), it follows the exterior and the bedroom v3.
