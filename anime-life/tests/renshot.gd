extends SceneTree
# Ren v7 in the game's own third-person rig and the game's own toon shader. Behind walking, behind running, and a
# front view for the face, at 3 m and 7 m of camera distance.
const DISTS := [3.0, 7.0]
var p
var head := 0.0

func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 6: await process_frame
	p = m.player
	head = p.TP_HEAD
	m.get_node("Touch").visible = false
	for nm in ["Traffic", "Bus", "CarDrive", "Train", "TrainNorth"]:
		var n = m.get_node_or_null(nm)
		if n != null: n.visible = false
	p.set_third_person(true)
	p.set_physics_process(false)
	p.teleport(Vector3(0, 0.1, -70)); p.yaw = 0.0; p.pitch = 0.0
	p.body.rotation.y = 0.0
	for i in 4: await process_frame
	print("RS body height %.3f m" % body_height())
	for d in DISTS:
		await shot(d, 1.2, "walk", false)
		await shot(d, 4.4643, "run", false)
		await shot(d, 1.2, "face", true)
	quit()

func body_height() -> float:
	var lo := 999.0
	var hi := -999.0
	for mi in p.body.find_children("*", "MeshInstance3D", true, false):
		var mm: MeshInstance3D = mi
		if mm.mesh == null: continue
		var box: AABB = mm.global_transform * mm.mesh.get_aabb()
		lo = minf(lo, box.position.y); hi = maxf(hi, box.position.y + box.size.y)
	return hi - lo

func shot(d: float, speed: float, name: String, front: bool) -> void:
	for i in 40:
		p.body.animate(speed, 1.0 / 60.0)
		await process_frame
	var pivot: Vector3 = p.global_position + Vector3(0, head, 0)
	var basis := Basis.from_euler(Vector3(0, p.yaw, 0))
	var off: Vector3 = basis * Vector3(p.TP_SHOULDER, 0.0, d)
	if front: off = basis * Vector3(0.0, 0.0, -d)
	p.cam.global_position = pivot + off
	if front:
		p.cam.look_at(pivot + Vector3(0, 0.22, 0), Vector3.UP)
	else:
		p.cam.global_rotation = Vector3(0, p.yaw, 0)
	await process_frame
	await process_frame
	var path := "/tmp/al/anime-life/ren_%s_%s.png" % [name, ("%dm" % int(d))]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("RS %s d=%.1f speed=%.2f body_y=%.3f visible=%s" % [path, d, speed, p.body.global_position.y, p.body.visible])
