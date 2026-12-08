extends SceneTree
# Before/after for the cafe floor albedo swap, from the game's own path: world/interior_tex.gd FLOOR_TEX is what loads.
# Day/night frozen, the room's occupants frozen, HUD off, tier pinned by AL_TIER. AL_TAG names the output file.
# Run: AL_TAG=before AL_TIER=2 xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/floorinstall.gd
var m
var org: Vector3
func _initialize():
	var tag := OS.get_environment("AL_TAG")
	if tag == "": tag = "frame"
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	root.get_node("Quality").perf_overlay = false
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false)
	dn.hour = 13.0; dn.apply()
	var tch = m.get_node_or_null("Touch")
	if tch != null: tch.visible = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room = m.interior
	org = room.global_position
	m.player.set_process(false); m.player.set_physics_process(false)
	# freeze everything in the room that animates, so two runs differ only by the floor texture
	for n in room.find_children("*", "Node3D", true, false):
		if n.has_method("animate"):
			n.set_process(false); n.set_physics_process(false)
	var floor: MeshInstance3D = room.get_node_or_null("TexFloor")
	if floor == null:
		print("NO TexFloor NODE"); quit(1); return
	var mat: StandardMaterial3D = floor.material_override
	if mat == null: mat = floor.mesh.surface_get_material(0)
	var tex := "none"
	if mat != null and mat.albedo_texture != null: tex = mat.albedo_texture.resource_path
	print("FLOOR TEX IN USE = ", tex)
	var cam := Camera3D.new(); cam.fov = 62.0; room.add_child(cam); cam.current = true
	cam.global_position = org + Vector3(2.60, 1.20, -2.20)
	cam.look_at(org + Vector3(-1.60, 0.30, 1.80), Vector3.UP)
	for k in 14: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://floorinstall_" + tag + ".png")
	print("shot ", tag, " ", img.get_width(), "x", img.get_height())
	quit()
