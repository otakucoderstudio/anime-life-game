extends SceneTree
# a traffic car after the per-material merge: does it still look whole?
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var tr = m.traffic
	var target = null
	for c in tr.cars:
		if String(c.model) == "car_hatch": target = c; break
	if target == null: print("CM no car"); quit(); return
	var n: Node3D = target.n
	var p = m.player
	p.set_physics_process(false)
	var cam: Camera3D = p.cam; cam.top_level = true; cam.fov = 50.0; cam.current = true
	for i in 6: await process_frame
	var pos: Vector3 = n.global_position
	cam.global_position = pos + Vector3(4.5, 1.9, 5.5); cam.look_at(pos + Vector3(0, 0.9, 0), Vector3.UP)
	for i in 3: await process_frame
	var parts := 0
	for g in n.find_children("*", "MeshInstance3D", true, false): parts += 1
	print("CM car ", n.name, " meshes now ", parts, " at ", pos)
	root.get_viewport().get_texture().get_image().save_png("/downloads/car_merged.png")
	quit()
