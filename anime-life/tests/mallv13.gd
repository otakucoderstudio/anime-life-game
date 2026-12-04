extends SceneTree
# v13: does the light LOD carry the escalators, and renders of the runs and of a ride
func _initialize():
	var lp = load("res://assets/models/mall/mall_v12_light.glb")
	var ln: Node3D = lp.instantiate()
	var lmi: MeshInstance3D = null
	for m in ln.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null: lmi = m; break
	var lv: PackedVector3Array = lmi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var n := 0
	for q in lv:
		if q.x > 3.0 and q.x < 11.5 and q.z > 2.8 and q.z < 8.2 and q.y > 0.4 and q.y < 5.7: n += 1
	print("MV light LOD verts in run_1/2 space: ", n, " of ", lv.size())
	ln.queue_free()
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.player
	var POS: Vector3 = m.mall.position
	p.set_physics_process(false)
	var cam: Camera3D = p.cam; cam.top_level = true; cam.fov = 55.0; cam.current = true
	cam.global_position = POS + Vector3(-1.0, 2.2, 6.0); cam.look_at(POS + Vector3(8.0, 2.6, 4.3), Vector3.UP)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/mall_v13_runs.png")
	p.set_physics_process(true)
	p.teleport(POS + Vector3(4.0, 0.8, 4.3)); p.yaw = -PI / 2.0
	for i in 600: await physics_frame
	cam.global_position = p.global_position + Vector3(-3.5, 1.6, 1.5); cam.look_at(p.global_position + Vector3(2.0, 0.4, -2.0), Vector3.UP)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/mall_v13_ride.png")
	print("MV ride end ", p.global_position - POS)
	quit()
