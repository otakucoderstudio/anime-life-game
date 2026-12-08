extends SceneTree
# The reference frame for the COLOR_0-alpha to UV2 move: same camera, same room, same session rules, so the pair can be
# compared pixel for pixel after the channel changes. Writes /downloads/al_aochannel_<tag>.png
#   tag=alpha  the bake reads COLOR_0 alpha (today)
#   tag=uv2    the bake reads TEXCOORD_1
func _initialize() -> void:
	var tag := "alpha"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="): tag = a.substr(6)
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_4_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	if m.interior == null: print("CHANNEL room did not build"); quit(1); return
	var org: Vector3 = m.interior.global_position
	var cam := Camera3D.new(); cam.fov = 72.0; root.add_child(cam); cam.current = true
	cam.global_position = org + Vector3(0.35, 1.50, 1.10)
	cam.look_at(org + Vector3(-1.60, 1.30, -2.267), Vector3.UP)
	for i in 12: await physics_frame
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_aochannel_%s.png" % tag)
	print("CHANNEL shot %s written" % tag)
	quit()
