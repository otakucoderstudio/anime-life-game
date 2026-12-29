# IS THE HOUSE'S SHELL STILL DRAWN WHILE THE PLAYER IS INSIDE? On the real path - the game's own door trigger, no
# bypass - this walks into kit 1 and records the shell's visible flag inside and again after stepping back out.
# The green plant seen in the kit-1 room is drawn by that shell, so this says whether it is still there for a player.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var ff = m.get("far_field")
	var dr: Dictionary = {}
	for d in ff.get("et_enter_doors"):
		var dd := d as Dictionary
		if String(dd.get("kind", "")) == "et_house_1_int": dr = dd; break
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	p.teleport(Vector3(door.x, 0.1, door.z + 5.0)); p.yaw = 0.0
	for i: int in 12: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 10: await process_frame
	var sh: Node3D = m.find_child("et_house_1_sand_shed_v2", true, false) as Node3D
	print("SHELLIN inside: frames %d  inside='%s'  shell visible=%s" % [f, str(m.get("inside_kind")), str(sh.visible if sh != null else "MISSING")])
	var vis := 0
	for e in m.get("et_shells"):
		if e[0] is GeometryInstance3D and (e[0] as GeometryInstance3D).visible: vis += 1
	print("SHELLIN et_shells entries %d, visible %d" % [(m.get("et_shells") as Array).size(), vis])
	p.teleport(Vector3(door.x, 0.1, door.z + 8.0))
	for i: int in 20: await process_frame
	print("SHELLIN outside: interior=%s  shell visible=%s" % [str(m.get("interior") != null), str(sh.visible if sh != null else "MISSING")])
	quit()
