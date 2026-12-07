extends SceneTree
# THE REAL DOOR PATH. A player walks in from the street, main snaps the street photo from the doorway, and the photo goes
# into the room's door hole. Shot twice: with the photo (the path a player takes) and with no photo at all (the new dark
# door shade that replaces the old frosted white panel).
const OUT := "/tmp/al/scratch_png/"
var m: Node
var pl: CharacterBody3D
var org: Vector3

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	for c in m.get_children():
		if c is CanvasLayer: c.visible = false
	pl = m.player
	var dr: Dictionary = {}
	for d in m.doors:
		if String(d.kind) == "et_house_1_int": dr = d; break
	if dr.is_empty():
		print("DOOR no door found for et_house_1_int"); quit(); return
	var p := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var ret := Vector3(float(dr.get("ret", [dr.side * 6.2, 0.1, dr.p[2]])[0]), 0.1, float(dr.get("ret", [dr.side * 6.2, 0.1, dr.p[2]])[2]))
	pl.teleport(ret)
	var dir := (p - ret).normalized()
	pl.yaw = atan2(-dir.x, -dir.z)
	for i in 10: await physics_frame
	await m._snap_door_view(ret, pl.yaw + PI)
	print("DOOR photo %s" % ("none" if m._door_tex == null else "%dx%d" % [m._door_tex.get_width(), m._door_tex.get_height()]))
	m.enter("et_house_1_int", ret)
	for i in 20: await physics_frame
	await _shoot("room_K")
	# now the no-photo case: the shade
	m.exit_interior()
	for i in 15: await process_frame
	m._door_tex = null
	m.enter("et_house_1_int", ret)
	for i in 20: await physics_frame
	await _shoot("room_L")
	quit()

func _shoot(nm: String):
	org = m.interior.global_position
	pl.teleport(org + Vector3(1.30, 0.41, 0.60))
	pl.yaw = 180.0
	for i in 30: await physics_frame
	if pl.body != null: pl.body.visible = true
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 62.0
	await process_frame
	cam.look_at_from_position(org + Vector3(0.75, 1.55, 2.35), org + Vector3(1.60, 1.30, -2.30), Vector3.UP)
	cam.current = true
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OUT + nm + ".png")
	# EVERY MESH IN THE ROOM, NAMED, WITH ITS WORLD AABB. Printed next to every frame so nobody has to eyeball a position
	# to talk about a piece of furniture again.
	var rows := []
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		rows.append([ab.size.length(), (mi as Node).name, ab])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 10):
		print("AABB %-22s x[%6.2f..%6.2f] y[%6.2f..%6.2f] z[%6.2f..%6.2f]" % [r[1], r[2].position.x, r[2].end.x, r[2].position.y, r[2].end.y, r[2].position.z, r[2].end.z])
	var shade: Array = m.interior.find_children("DoorShade", "MeshInstance3D", true, false)
	var view: Array = m.interior.find_children("DoorView", "MeshInstance3D", true, false)
	print("SHOT %s saved  DoorView=%d DoorShade=%d pools=%d lamps=%d" % [nm, view.size(), shade.size(), m.interior.find_children("CeilingPool","MeshInstance3D",true,false).size(), m.interior.find_children("LampFixture","MeshInstance3D",true,false).size()])
