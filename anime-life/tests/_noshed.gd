extends SceneTree
# Which mesh draws the "window"? Hide the sand-shed mesh and re-shoot the identical camera.
var m: Node
var pl: CharacterBody3D
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	pl = m.player
	var org: Vector3 = m.interior.global_position
	pl.teleport(org + Vector3(0.0, 0.34, 1.6)); pl.yaw = 0.0; pl.pitch = deg_to_rad(-4.0)
	for i in 30: await physics_frame
	for i in 10: await process_frame
	var hit := 0
	for n in _all(m.interior):
		if n is MeshInstance3D and str(n.name).begins_with("et_house_1_sand_shed"):
			print("HIDING %s  (aabb %s)" % [n.name, str(n.get_aabb())])
			n.visible = false
			hit += 1
	print("hid %d sand-shed meshes" % hit)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/al_h1v21_noshed.png")
	print("SAVED al_h1v21_noshed")
	quit()

func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
