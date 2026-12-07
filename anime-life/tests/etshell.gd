extends SceneTree
# EAST TOWN: THE INTERIOR AGAINST ITS SHELL, in one frame and with the numbers. Both models are loaded as they ship, set on
# the ground side by side, and measured from their own bounds; the camera looks along the front wall so the two front faces
# can be compared in the picture as well as in the print.
func _initialize():
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 1.0
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.light_energy = 1.2; world.add_child(sun)
	var pairs := [
		["res://assets/models/easttown/et_house_1_sand_shed.glb", "res://assets/models/interiors_v3/interior_house_a_v1.glb", 0.0],
		["res://assets/models/easttown/et_house_4_green_bungalow.glb", "res://assets/models/interiors_v3/interior_house_b_v1.glb", 12.0],
	]
	for pr in pairs:
		var shell: Node3D = (load(pr[0]) as PackedScene).instantiate()
		shell.position = Vector3(float(pr[2]), 0, 0); world.add_child(shell)
		var inter: Node3D = (load(pr[1]) as PackedScene).instantiate()
		inter.position = Vector3(float(pr[2]) + 6.0, 0, 0); world.add_child(inter)
		await process_frame
		var sb := _bounds(shell); var ib := _bounds(inter)
		print("ETSHELL %s shell z %.2f..%.2f x %.2f..%.2f | %s interior z %.2f..%.2f x %.2f..%.2f" % [
			String(pr[0]).get_file(), sb.position.z, sb.position.z + sb.size.z, sb.position.x, sb.position.x + sb.size.x,
			String(pr[1]).get_file(), ib.position.z, ib.position.z + ib.size.z, ib.position.x, ib.position.x + ib.size.x])
		print("ETSHELL   front gap (interior front minus shell front) = %.2f m, rear = %.2f m" % [
			(ib.position.z - sb.position.z), ((ib.position.z + ib.size.z) - (sb.position.z + sb.size.z))])
	var cam := Camera3D.new(); world.add_child(cam)
	cam.fov = 50.0
	cam.global_position = Vector3(9.0, 9.0, 27.0)
	cam.look_at(Vector3(9.0, 2.2, 0.0), Vector3.UP)
	cam.current = true
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/etshell_pair.png")
	quit()

func _bounds(n: Node3D) -> AABB:
	var out := AABB(); var first := true
	for g in n.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null: continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		if first: out = b; first = false
		else: out = out.merge(b)
	return out
