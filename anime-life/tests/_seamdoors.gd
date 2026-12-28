# CAN THE OTHER THREE EAST TOWN KINDS GO SEAMLESS? Every door record has to carry what _enter_seamless needs:
# an org, a yaw, and a shell that shell_at() can find. This prints, per kind, how many doors there are and how many
# carry each field, so the answer is a count and not an assumption.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var doors: Array = m.get("doors")
	print("SEAMDOORS %d door records" % doors.size())
	var by: Dictionary = {}
	for dr in doors:
		var k := String(dr.get("kind", "?"))
		if not by.has(k): by[k] = {"n": 0, "org": 0, "yaw": 0, "thr": 0, "ret": 0, "seam": 0, "sample": dr}
		var d: Dictionary = by[k]
		d["n"] += 1
		if dr.has("org"): d["org"] += 1
		if dr.has("yaw"): d["yaw"] += 1
		if dr.has("threshold"): d["thr"] += 1
		if dr.has("ret"): d["ret"] += 1
		if bool(dr.get("seamless", false)): d["seam"] += 1
	for k in by:
		var d: Dictionary = by[k]
		var sm: Dictionary = d["sample"]
		print("SEAMDOORS %-18s n %2d  org %2d  yaw %2d  threshold %2d  ret %2d  seamless %2d   sample org %s yaw %s" % [
			k, d["n"], d["org"], d["yaw"], d["thr"], d["ret"], d["seam"],
			str(sm.get("org", "MISSING")), str(sm.get("yaw", "MISSING"))])
	# and can the far field find the shell for one lot of each kind
	var ff = m.get("far_field")
	for k in by:
		var sm: Dictionary = by[k]["sample"]
		if not sm.has("org"): continue
		var org := Vector3(float(sm.org[0]), 0.0, float(sm.org[2]))
		var ok: bool = ff.has_method("shell_at") and ff.shell_at(org, true)
		ff.shell_at(org, false)
		print("SEAMDOORS shell_at for %-18s at org %s : %s" % [k, str(org), str(ok)])
	quit()
