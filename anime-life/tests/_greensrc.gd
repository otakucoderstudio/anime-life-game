# WHO DRAWS THE GREEN? Same camera as the stop-point frame. The pixel of the green triangle is sampled three times:
# as it stands, with the room mesh hidden, and with the shell hidden. Whichever removal changes it is the mesh that
# draws it - a layer test, not a colour guess.
extends SceneTree
func _pix(cam: Camera3D) -> String:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var c := img.get_pixel(int(img.get_width() * 0.266), int(img.get_height() * 0.728))
	return "(%d, %d, %d)" % [c.r * 255, c.g * 255, c.b * 255]
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	var fwd := Vector3(0.37, 0.0, -0.93).normalized()
	var stop := Vector3(270.543, 0.0, -100.272)
	cam.global_position = Vector3(stop.x - fwd.x * 0.8, 1.60, stop.z - fwd.z * 0.8)
	cam.rotation = Vector3(0.0, -0.3736, 0.0)
	for i: int in 8: await process_frame
	print("GREENS src as it stands      %s" % await _pix(cam))
	var roommesh: Node3D = m.find_child("et_house_1_int", true, false) as Node3D
	if roommesh != null: roommesh.visible = false
	for i: int in 4: await process_frame
	print("GREENS room mesh hidden      %s" % await _pix(cam))
	if roommesh != null: roommesh.visible = true
	var shell: Node3D = m.find_child("et_house_1_sand_shed_v2", true, false) as Node3D
	if shell != null: shell.visible = false
	for i: int in 4: await process_frame
	print("GREENS shell hidden          %s" % await _pix(cam))
	if shell != null: shell.visible = true
	var ff: Node3D = m.get("far_field") as Node3D
	if ff != null: ff.visible = false
	for i: int in 4: await process_frame
	print("GREENS far_field hidden      %s" % await _pix(cam))
	quit()
