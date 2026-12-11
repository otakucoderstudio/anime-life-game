extends SceneTree
# EAST TOWN v2.1: the door as authored, closed and open, from the street at 4 m. Leaf slide is driven by the player's
# distance (3.16 m), so the open frame is taken after he walks up to the door.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var leaves: Array = m.find_children("ETLeaves_*", "MultiMeshInstance3D", true, false)
	var total := 0; var near_leaf := Vector3.ZERO; var near_node = null; var near_i := -1
	for lf in leaves:
		var mm: MultiMesh = (lf as MultiMeshInstance3D).multimesh
		total += mm.instance_count
		for i in mm.instance_count:
			var xf: Transform3D = (lf as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i)
			if near_node == null and xf.origin.x > 246.0 and xf.origin.x < 249.0:
				near_node = lf; near_i = i; near_leaf = xf.origin
	print("ET21 leaf instances %d  test leaf at (%.3f, %.3f, %.3f)" % [total, near_leaf.x, near_leaf.y, near_leaf.z])
	var pl = m.player
	pl.teleport(Vector3(0.0, 0.6, 0.0)); for i in 20: await physics_frame
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 55.0
	cam.global_position = Vector3(near_leaf.x, 1.62, near_leaf.z + 4.0)
	cam.look_at(Vector3(near_leaf.x, 1.05, near_leaf.z), Vector3.UP)
	cam.current = true
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/et_door_closed.png")
	pl.teleport(Vector3(near_leaf.x, 0.6, near_leaf.z + 1.9))
	for i in 90: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/et_door_open.png")
	var mm3: MultiMesh = (near_node as MultiMeshInstance3D).multimesh
	var now: Transform3D = (near_node as MultiMeshInstance3D).global_transform * mm3.get_instance_transform(near_i)
	print("ET21 leaf moved from x %.3f to %.3f  (dx %.3f)  player at (%.2f, %.2f)" % [near_leaf.x, now.origin.x, now.origin.x - near_leaf.x, pl.global_position.x, pl.global_position.z])
	quit()
