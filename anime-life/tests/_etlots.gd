# HOW MANY LOTS SHARE A KIT, AND DOES _standing_room TELL THEM APART? Prints every East Town door record by kind and
# origin, then what _standing_room returns when two rooms of the same kind are standing at different lots.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var ff = m.get_node_or_null("FarField")
	var by_kind := {}
	for d in ff.et_enter_doors:
		var k := String(d.get("kind", ""))
		if not by_kind.has(k): by_kind[k] = []
		var o: Array = d["org"]
		(by_kind[k] as Array).append("(%.2f, %.2f)" % [float(o[0]), float(o[2])])
	print("LOTS %d door records" % ff.et_enter_doors.size())
	for k in by_kind:
		print("LOTS %-18s %2d lots  orgs %s" % [k, (by_kind[k] as Array).size(), str(by_kind[k])])
	quit()
