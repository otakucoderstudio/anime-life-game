# H4'S ROOM, FROM FOUR PLACES A PERSON COULD STAND. One run, one room, eye at 1.60 m, four headings, so the frame that
# goes with the house is chosen by looking rather than by trusting the first camera that happened to be free.
#   xvfb-run -a -s '-screen 0 1280x720x24' godot --path . --rendering-driver opengl3 -s tests/_h4view.gd
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_4_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	if m.interior == null:
		print("H4VIEW interior never built"); quit(1); return
	var org: Vector3 = m.interior.global_position
	var p = m.player
	var views := [
		[Vector3(0.0, 1.60, 2.60), 0.0, "north end looking south"],
		[Vector3(0.0, 1.60, -1.80), PI, "south end looking north"],
		[Vector3(-2.20, 1.60, 0.50), -PI * 0.5, "west side looking east"],
		[Vector3(2.20, 1.60, 0.50), PI * 0.5, "east side looking west"],
	]
	var i := 0
	for v in views:
		p.teleport(org + (v[0] as Vector3))
		p.yaw = float(v[1])
		if p.get("pitch") != null: p.set("pitch", -0.05)
		for k: int in 14: await process_frame
		await _shot("/tmp/h4v%d.png" % i)
		print("H4VIEW %d %s from (%.2f,%.2f,%.2f)" % [i, String(v[2]), (v[0] as Vector3).x, (v[0] as Vector3).y, (v[0] as Vector3).z])
		i += 1
	quit(0)
