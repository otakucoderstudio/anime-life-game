# IS THE HOUSE'S SHELL DRAWN WHILE THE PLAYER IS INSIDE, FOR EACH KIT? Real path, the game's own door trigger.
# One kit per process (KIT env), printed and quit immediately - no second walk, which is what hung the last probe.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var ff = m.get("far_field")
	var want := OS.get_environment("KIT")
	var dr: Dictionary = {}
	for d in ff.get("et_enter_doors"):
		var dd := d as Dictionary
		if String(dd.get("kind", "")) == want: dr = dd; break
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	p.teleport(Vector3(door.x, 0.1, door.z + 5.0)); p.yaw = 0.0
	for i: int in 10: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 4: await process_frame
	var shellname := "et_house_%s_sand_shed_v2" % ""
	var found := "-"
	for n in m.find_children("et_house_*_v2", "Node3D", true, false):
		var n3 := n as Node3D
		if String(n3.name).contains("_col"): continue
		found = "%s visible=%s" % [String(n3.name), str(n3.visible)]
	print("SHELLKITS %-18s frames %d inside='%s'  shells: %s" % [want, f, str(m.get("inside_kind")), found])
	quit()
