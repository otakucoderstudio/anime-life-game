# WHAT TAKES THE SHELL'S PLACE? On the real path, walk into the office and record every shell's visible flag while
# inside, then step back out and record them again.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		var dd := d as Dictionary
		if bool(dd.get("seamless", false)) and String(dd.get("kind", "")) == "office": dr = dd; break
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	p.teleport(door + Vector3(0,0,-5.0)); p.yaw = PI
	for i: int in 12: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 8: await process_frame
	var shells: Array = m.get("et_shells")
	var vis_in := 0
	for e in shells:
		if e[0] is GeometryInstance3D and (e[0] as GeometryInstance3D).visible: vis_in += 1
	print("SHELLSWAP inside: frames %d  interior=%s  shells %d, visible %d" % [f, str(m.get("interior") != null), shells.size(), vis_in])
	p.teleport(door + Vector3(0,0,-8.0))
	for i: int in 20: await process_frame
	var vis_out := 0
	for e in shells:
		if e[0] is GeometryInstance3D and (e[0] as GeometryInstance3D).visible: vis_out += 1
	print("SHELLSWAP outside: interior=%s  shells %d, visible %d" % [str(m.get("interior") != null), shells.size(), vis_out])
	quit()
