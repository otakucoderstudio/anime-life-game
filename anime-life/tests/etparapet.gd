extends SceneTree
# WEST EDGE OF THE LEVEL-1 STRIP: is it guarded now, and does the player stop instead of falling.
var m: Node
var pl: CharacterBody3D
var org: Vector3

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 30: await physics_frame
	pl = m.player
	org = m.interior.global_position
	for n in m.interior.find_children("FloorGrain", "MeshInstance3D", true, false):
		print("PARA FloorGrain y=%.4f (slab top 0.260, was 0.263)" % ((n as MeshInstance3D).global_position.y - org.y))
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	# horizontal ray west at level-1 walking height, and at two more heights
	for yy in [3.60, 3.90, 4.25]:
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(org + Vector3(1.60, yy, -4.30), org + Vector3(-3.20, yy, -4.30)))
		print("PARA west ray at y=%.2f absolute -> %s" % [yy, ("hit x=%.3f" % (h["position"].x - org.x)) if not h.is_empty() else "OPEN (nothing there)"])
	# walk west along the strip
	pl.teleport(org + Vector3(1.60, 3.50, -4.30)); pl.yaw = PI * 0.5
	for i in 12: await physics_frame
	var p0 := pl.global_position - org
	Input.action_press("ui_up")
	var minx := 9.0
	for i in 140:
		await physics_frame
		minx = minf(minx, pl.global_position.x - org.x)
	Input.action_release("ui_up")
	for i in 6: await physics_frame
	var p := pl.global_position - org
	print("PARA walk west from x %.3f ended x=%.3f y=%.3f z=%.3f min_x=%.3f fell=%s stopped_at_edge=%s" % [p0.x, p.x, p.y, p.z, minx, str(p.y < 3.0), str(p.y > 3.2 and p.x < -2.70)])
	quit()
