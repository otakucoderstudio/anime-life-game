# THE BLACK TRIANGLE AT THE CEILING CORNER in room_3_inside.png (screen x 850-895, y 70-145). Is it a hole in the
# shell or the stair well? Rays are fired from that picture's own camera through that patch of screen and told what
# they meet. Camera: (269.96, 0.6, -100.6) yaw 0, fov 60, 1429x804. Room org (271.5, 0, -101.5) yaw PI.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var doors: Array = m.get("doors")
	var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr)
	m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var eye := Vector3(269.96, 0.6, -100.6)
	var W := 1429.0; var H := 804.0
	var fov := deg_to_rad(60.0)
	var tanv := tan(fov * 0.5); var tanh := tanv * (W / H)
	var miss := 0; var total := 0
	for px in [845, 860, 875, 890, 905]:
		for py in [65, 90, 115, 140, 165]:
			var ndc_x := (float(px) / W) * 2.0 - 1.0
			var ndc_y := 1.0 - (float(py) / H) * 2.0
			var dir := Vector3(ndc_x * tanh, ndc_y * tanv, -1.0).normalized()
			var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 12.0)
			q.collide_with_areas = false
			var r: Dictionary = sp.intersect_ray(q)
			total += 1
			if r.is_empty():
				miss += 1
				print("BLACKTRI px(%d,%d) -> NOTHING within 12 m" % [px, py])
			else:
				var pos: Vector3 = r.position
				print("BLACKTRI px(%d,%d) -> %s at (%.3f, %.3f, %.3f)  %.2f m away" % [px, py, String((r.collider as Node).name), pos.x, pos.y, pos.z, (pos - eye).length()])
	print("BLACKTRI %d of %d rays found nothing" % [miss, total])
	quit()
