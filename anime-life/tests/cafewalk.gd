extends SceneTree
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "x"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	p.teleport(Vector3(-135, 1.0, -200)); p.yaw = PI
	for i in 20: await physics_frame
	var ss := root.world_3d.direct_space_state
	var o := Vector3(-135, 0, -172)
	if m.has_node("FarField/SeaCafe"):
		var f := ss.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(-4, 3, 0), o + Vector3(-4, -1, 0)))
		print("CAFE floor y=", f.position.y if f.size() > 0 else -99.0)
		# door gap: ray along z through the front door centre at chest height must pass the glass line (x=0)
		var d := ss.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, 1.0, -12), o + Vector3(0, 1.0, 0)))
		print("CAFE door ray hit=", d.size() > 0, " at z=", (d.position.z - o.z) if d.size() > 0 else 0.0)
		var w := ss.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(-3, 1.0, -12), o + Vector3(-3, 1.0, 0)))
		print("CAFE wall ray hit=", w.size() > 0, " at z=", (w.position.z - o.z) if w.size() > 0 else 0.0)
	var shots := [["c1", Vector3(-135, 2.0, -196), 0.0, 0.0], ["c2", Vector3(-150, 3.0, -190), 0.0, 0.0], ["c3", Vector3(-135, 1.6, -179.5), 0.0, 0.0], ["c4", Vector3(-135, 1.6, -170), 0.0, 0.0]]
	for s in shots:
		p.teleport(s[1]); p.yaw = PI + deg_to_rad(s[2]); p.pitch = s[3]
		for i in 4: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/ln_%s_%s.png" % [tag, s[0]])
	quit()
