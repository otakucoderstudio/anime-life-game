extends SceneTree
# THE THREE FRAMES THE MERGE HANGS ON, plus the angle nobody shoots: a band that stands on the shell instead of her wall
# only shows from hard along the wall. Also a pixel reading off the classroom ceiling with the junction mesh on and off,
# so the question "is the ceiling dark because of the band or because of the light" is answered by a number, not an eye.
const OUT := "/tmp/al/scratch_png/"
var m: Node
var pl: CharacterBody3D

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
	var p := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var ret := Vector3(float(dr.get("ret", [dr.side * 6.2, 0.1, dr.p[2]])[0]), 0.1, float(dr.get("ret", [dr.side * 6.2, 0.1, dr.p[2]])[2]))
	pl.teleport(ret)
	var dir := (p - ret).normalized()
	pl.yaw = atan2(-dir.x, -dir.z)
	for i in 10: await physics_frame
	await m._snap_door_view(ret, pl.yaw + PI)
	m.enter("et_house_1_int", ret)
	for i in 20: await physics_frame
	var org: Vector3 = m.interior.global_position
	pl.teleport(org + Vector3(1.30, 0.41, 0.60)); pl.yaw = 180.0
	for i in 30: await physics_frame
	await _shot("room_W2", org + Vector3(0.75, 1.55, 2.35), org + Vector3(1.60, 1.30, -2.30))
	# hard along the back wall, looking at the +z wall from the inside at a grazing angle
	# THE WALL BEHIND THE CAMERA, FACE ON: the raycast put its band at z 3.39 while her own wall box stops at 3.31, so this
	# is the frame that says whether the band is on her wall or standing in the shell behind it.
	await _shot("room_Z", org + Vector3(0.0, 1.55, -1.60), org + Vector3(0.0, 1.20, 3.39))
	m.exit_interior()
	for i in 15: await process_frame
	m.enter("school", Vector3(0, 0.1, -20))
	for i in 20: await physics_frame
	pl.teleport(m.interior.global_position + Vector3(1.2, 0.4, -4.5)); pl.yaw = PI
	for i in 10: await physics_frame
	m.enter_nested("school_classroom", Vector3(0, 0, -4.5))
	for i in 30: await physics_frame
	var c2: Vector3 = m.interior.global_position
	var sp: Dictionary = m.interior_specs[m.inside_kind]
	var hz: float = float(sp.get("hz", 3.0)); var dx: float = float(sp.get("door_x", 0.0))
	await _shot("room_X2", c2 + Vector3(dx, 1.55, 1.2), c2 + Vector3(dx, 1.20, -hz))
	# and the same frame with the junction mesh gone
	var jn: Array = m.interior.find_children("CeilingPool", "MeshInstance3D", true, false)
	for n in jn: (n as MeshInstance3D).visible = false
	await _shot("room_X3", c2 + Vector3(dx, 1.55, 1.2), c2 + Vector3(dx, 1.20, -hz))
	print("LOOK junctions_meshes=%d" % jn.size())
	quit()

func _shot(nm: String, from: Vector3, to: Vector3):
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 62.0
	await process_frame
	cam.look_at_from_position(from, to, Vector3.UP)
	cam.current = true
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(OUT + nm + ".png")
	# ceiling samples: top strip of the frame, three columns
	var ys: int = int(img.get_height() * 0.06)
	var row := []
	for xf in [0.25, 0.5, 0.75]:
		var c: Color = img.get_pixel(int(img.get_width() * xf), ys)
		row.append("%.2f,%.2f,%.2f" % [c.r, c.g, c.b])
	print("SHOT %s ceiling@y6%% %s" % [nm, " | ".join(row)])
	cam.queue_free()
