# THE STOOP FROM THE STREET, at eye height, so the lip claim is a picture.
#   xvfb-run -a godot --path . --fixed-fps 60 -s tests/_stoopstill.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 40: await process_frame
	var dr := {}
	for d in m.doors:
		if bool(d.get("seamless", false)): dr = d; break
	if dr.is_empty(): print("STILL no seamless door"); quit(1); return
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var ret := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
	var dir: Vector3 = (door - ret).normalized()
	# DAYLIGHT, and further out: the lip question is a daytime question.
	if m.daynight != null:
		m.daynight.hour = 12.0
		m.daynight.hour_seconds = 1.0e9
		m.daynight.apply()
	var cam := Camera3D.new()
	cam.fov = 55.0
	root.add_child(cam)
	cam.global_position = door - dir * 4.6 + Vector3(0, 1.62, 0)
	cam.look_at(Vector3(door.x, 0.35, door.z), Vector3.UP)
	cam.current = true
	for i: int in 20: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png("/tmp/stoop_eye.png")
		print("STILL saved /tmp/stoop_eye.png %dx%d, camera at %s looking at the threshold" % [img.get_width(), img.get_height(), str(cam.global_position)])
	quit(0)
