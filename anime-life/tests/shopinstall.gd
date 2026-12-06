extends SceneTree
# The final ShopWorker in the game's own renderer: idle at 3 m for the chest, walk phase 27 for the slit, side phase 13
# for the hip edge, and a sweep of every walk phase scored for the trouser-in-front-of-apron wedge, then the worst phase
# shot front and side at 3 m. A navy pixel with brown either side of it at the same height is the wedge signature.
var m
var ch
var cam: Camera3D
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 12: await process_frame
	var room: Node3D = m.interior; var org: Vector3 = room.global_position
	ch = load("res://actors/character.gd").new(); room.add_child(ch)
	if not ch.setup(1.0, "res_shopworker"):
		print("NO BODY"); quit(1); return
	ch.global_position = org + Vector3(0.6, 0.0, -1.0); ch.rotation.y = PI   # clear floor between the tables and the counter
	m.player.set_process(false); m.player.set_physics_process(false)
	cam = Camera3D.new(); cam.fov = 55.0; room.add_child(cam); cam.current = true
	_place("front")
	await _pose("idle", 0.0, "res://shop_idle_front3m.png")
	await _pose("walk", 27.0 / 67.0, "res://shop_walk_p27.png")
	_place("side")
	await _pose("walk", 13.0 / 67.0, "res://shop_walk_p13_side.png")
	_place("front")
	var worst := 0.0; var worst_i := 0; var scores := []
	for i in 68:
		var t: float = float(i) / 67.0
		ch.ap.play("walk"); ch.ap.speed_scale = 0.0; ch.ap.seek(ch.ap.current_animation_length * t, true)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var s := _wedge()
		scores.append(s)
		if s > worst: worst = s; worst_i = i
	print("wedge scores (phase:count) = ", scores)
	print("WORST phase=", worst_i, " score=", worst)
	_place("front")
	await _pose("walk", float(worst_i) / 67.0, "res://shop_worst_front.png")
	_place("side")
	await _pose("walk", float(worst_i) / 67.0, "res://shop_worst_side.png")
	print("done")
	quit()
func _place(which: String) -> void:
	var p: Vector3 = ch.global_position
	if which == "front":
		cam.global_position = p + Vector3(0.0, 1.15, 2.4); cam.look_at(p + Vector3(0, 0.95, 0), Vector3.UP)
	else:
		cam.global_position = p + Vector3(2.4, 1.15, 0.0); cam.look_at(p + Vector3(0, 0.95, 0), Vector3.UP)
func _pose(clip: String, t: float, path: String) -> void:
	ch.ap.play(clip); ch.ap.speed_scale = 0.0; ch.ap.seek(ch.ap.current_animation_length * t, true)
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
func _wedge() -> int:
	var img := root.get_viewport().get_texture().get_image()
	var W := img.get_width(); var H := img.get_height()
	var n := 0
	for y in range(int(H * 0.28), int(H * 0.82), 2):
		for x in range(int(W * 0.40), int(W * 0.60), 2):
			var c := img.get_pixel(x, y)
			var navy: bool = c.b > c.r + 0.08 and c.b > 0.18 and c.r < 0.38
			if not navy: continue
			var l := img.get_pixel(x - 10, y); var rr := img.get_pixel(x + 10, y)
			var brown_l: bool = l.r > 0.30 and l.r > l.b + 0.06
			var brown_r: bool = rr.r > 0.30 and rr.r > rr.b + 0.06
			if brown_l and brown_r: n += 1
	return n
