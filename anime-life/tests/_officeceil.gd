extends SceneTree
# SCRATCH: does the delivered room load, does the sign go, and where does the light land?
func _initialize() -> void:
	var sh = load("res://world/shells.gd").new()
	var e := {"layout": "office", "shell": "tower_g_14m_v1_4", "palette": 0,
		"asset": "res://assets/models/shells/does_not_exist.glb", "l": {"id": "G3", "height": 14.0}}
	var it = load("res://world/interior.gd").new()
	root.add_child(it)
	it.build("office", sh.spec_for(e), {})
	var n := 0
	for l in it.find_children("*", "Label3D", true, false):
		if (l as Label3D).text.begins_with("NO ROOM"): n += 1
	var lt := ""
	for c in it.get_children():
		if c is OmniLight3D: lt = "omni at y %.4f" % (c as OmniLight3D).position.y
	print("PLCHECK delivered %s | NO ROOM signs %d | %s" % [str(it.delivered_room), n, lt])
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.6, -1.30); cam.rotation_degrees = Vector3(0, 180, 0); cam.fov = 70
	root.add_child(cam); cam.current = true
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.light_energy = 1.2
	root.add_child(sun)
	for i: int in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/office_after.png")
	print("PLCHECK saved /tmp/office_after.png")
	quit(0)
