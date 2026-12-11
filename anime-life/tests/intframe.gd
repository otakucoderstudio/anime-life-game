extends SceneTree
# Two frames for the record: cafe facade with the door prompt, and the same room inside with the player in shot.
var m
var keep := {}

func _mark_chain(n: Node) -> void:
	var p := n
	while p: keep[p] = true; p = p.get_parent()

func _find_text(n: Node, sub: String) -> Node:
	for c in n.get_children():
		if (c is Label or c is Button) and String(c.text).contains(sub): return c
		var r := _find_text(c, sub)
		if r: return r
	return null

func _collect(n: Node, out: Array[CanvasItem]) -> void:
	for c in n.get_children():
		if c is CanvasItem: out.append(c)
		_collect(c, out)

func _hud() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	_collect(m, out)
	for ch in root.get_children():
		if ch is CanvasItem: out.append(ch)
		_collect(ch, out)
	for ch in m.get_children():
		if ch is CanvasLayer: _collect(ch, out)
	return out

func _hide_hud_except(sub: String) -> void:
	var lbl := _find_text(m, sub)
	if lbl: _mark_chain(lbl)
	var all := _hud()
	for ci in all:
		if not keep.has(ci): ci.visible = false
	print("IF prompt=", lbl, " hid=", all.size() - keep.size())

func _hide_hud() -> void:
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in _hud(): ci.visible = false

func _initialize():
	var kind := OS.get_environment("AL_KIND") if OS.get_environment("AL_KIND") != "" else "cafe"
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	m.get_node("DayNight").set_process(false)
	root.get_node("Quality").perf_overlay = false
	var dr := {}
	for d in m.doors:
		if String(d.kind) == kind: dr = d; break
	var dp := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var spec: Dictionary = m.interior_specs[kind]
	# A: the facade, prompt up
	m.player.teleport(Vector3(dp.x - 2.6, 0.1, dp.z + 0.7)); m.player.yaw = -PI / 2.0
	for i in 30: await process_frame
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/cafe_a_facade.png")
	print("IF A shot")
	# B: inside, player in shot, camera behind the counter looking back at the doorway
	m._enter_fade(kind, Vector3(dp.x - 2.0, 0.1, dp.z))
	for i in 40: await process_frame
	var hx := float(spec.get("hx", 3.0)); var hz := float(spec.get("hz", 3.0)); var dx := float(spec.get("door_x", 0.0))
	var base: Vector3 = m.interior.global_position
	m.player.set_third_person(true)
	m.player.teleport(base + Vector3(dx - 0.35, 0.1, -hz + 1.55)); m.player.yaw = PI
	m.player.pitch = -0.06
	for i in 6: await process_frame
	m.player.set_physics_process(false)
	m.player.body.visible = true
	print("IF body=", m.player.body, " vis=", m.player.body.visible, " at=", m.player.global_position)
	_hide_hud()
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 70.0
	cam.global_position = base + Vector3(dx + hx * 0.52, 2.5, hz * 0.95)
	cam.look_at(base + Vector3(dx - 0.35, 1.05, -hz + 1.55), Vector3.UP)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/cafe_b_inside.png")
	if m._door_tex != null: m._door_tex.get_image().save_png("/tmp/al/anime-life/door_photo.png")
	print("IF B shot")
	quit()
