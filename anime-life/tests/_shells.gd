# IS THE SAND SHED IN et_shells AT ALL? Two different faults look the same from outside: the shell was never
# registered (a data gap) or it is registered and the step-aside never fires (a code gap). This prints the list and
# each entry's node name, then says whether the kit-1 shell is in it, while the player is inside room 1.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var shells: Array = m.get("et_shells")
	print("SHELLS et_shells count %d  player at (%.2f, %.2f, %.2f)  inside='%s'" % [shells.size(), m.player.global_position.x, m.player.global_position.y, m.player.global_position.z, str(m.get("inside_kind"))])
	var found := false
	for e in shells:
		var mm = e[0]
		var nm := String((mm as Node).name) if mm != null else "-"
		var idx: int = e[1]
		var xf: Transform3D = e[2]
		var vis := "-"
		if mm is GeometryInstance3D: vis = str((mm as GeometryInstance3D).visible)
		print("SHELLS entry '%s' instance %d  at (%.2f, %.2f, %.2f)  visible %s" % [nm, idx, xf.origin.x, xf.origin.y, xf.origin.z, vis])
		if nm.contains("sand_shed"): found = true
	print("SHELLS kit-1 sand shed registered in et_shells: %s" % str(found))
	var sh: Node3D = m.find_child("et_house_1_sand_shed_v2", true, false) as Node3D
	print("SHELLS node et_house_1_sand_shed_v2 visible = %s" % str(sh.visible if sh != null else "MISSING"))
	quit()
