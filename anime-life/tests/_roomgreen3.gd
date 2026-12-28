# IS THE GREEN THE HOUSE SHELL STILL BEING DRAWN? Two frames from the same camera, one as it stands and one with the
# district shell hidden. If the green goes in the second, the room is being shown with its own exterior around it.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var doors: Array = m.get("doors"); var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam)
	cam.global_position = Vector3(269.96, 0.6, -102.6); cam.rotation = Vector3(0, PI, 0); cam.current = true
	for i: int in 8: await process_frame
	var shell: Node3D = m.find_child("et_house_1_sand_shed_v2", true, false) as Node3D
	var shellcol: Node3D = m.find_child("et_house_1_sand_shed_v2_col", true, false) as Node3D
	print("ROOMGREEN3 shell found=%s visible=%s  shellcol found=%s" % [str(shell != null), str(shell.visible if shell != null else false), str(shellcol != null)])
	await _shot("/downloads/green_a.png")
	if shell != null: shell.visible = false
	var ff: Node3D = m.get("far_field") as Node3D
	if ff != null: ff.visible = false
	if shellcol != null: shellcol.visible = false
	for i: int in 6: await process_frame
	await _shot("/downloads/green_c.png")
	print("ROOMGREEN3 shots saved: green_a.png (as is), green_b.png (shell hidden)")
	quit()
