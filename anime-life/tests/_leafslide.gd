extends Node
# THE SLIDE, measured. Builds the district's lots, then checks the four things the leaf has to do:
#   1. every tower lot has its own leaf node (the leaf is not baked into the cell mesh)
#   2. the leaf moves exactly the travel the door carries, along the lot's own +X
#   3. one leaf is open at a time
#   4. the hysteresis holds: it does not close again until the player is past the close radius
func _ready() -> void:
	var d: Node3D = load("res://world/district.gd").new()
	add_child(d)
	d.call("_lots")
	for i in 5: await get_tree().process_frame
	var slots: Dictionary = d.get("leaf_slots")
	print("LEAFSLIDE lots with a leaf=%d" % slots.size())
	if slots.is_empty():
		print("LEAFSLIDE FAIL: no leaf nodes at all")
		get_tree().quit(1); return
	var fails := 0
	# 2. travel per lot, and that the node really moves by it
	for k in slots:
		var s: Dictionary = slots[k]
		var li: MeshInstance3D = s["node"]
		var home: Vector3 = s["home"]
		var t: float = float(s["travel"])
		d.call("leaf_slide", k, true)
		await get_tree().create_timer(0.35).timeout
		var moved: float = (li.position - home).length()
		var dir: Vector3 = s["dir"]
		var along: float = (li.position - home).dot(dir)
		if absf(along - t) > 0.001 or absf(moved - t) > 0.001:
			print("LEAFSLIDE FAIL %s moved %.4f along %.4f, expected %.4f" % [String(k), moved, along, t])
			fails += 1
		d.call("leaf_slide", k, false)
		await get_tree().create_timer(0.3).timeout
		if (li.position - home).length() > 0.001:
			print("LEAFSLIDE FAIL %s did not return home" % String(k))
			fails += 1
	var first: String = String(slots.keys()[0])
	var dp: Vector3 = slots[first]["door"]
	print("LEAFSLIDE travel first=%.4f last=%.4f (lot %s)" % [float(slots[first]["travel"]), float(slots[slots.keys()[slots.size()-1]]["travel"]), first])
	# 3. one at a time: stand on the first doorway
	var open1: String = d.call("leaf_update", dp + Vector3(0, 0, 0.2))
	await get_tree().create_timer(0.35).timeout
	var n := 0
	for k in slots:
		var li2: MeshInstance3D = slots[k]["node"]
		if (li2.position - (slots[k]["home"] as Vector3)).length() > 0.001: n += 1
	print("LEAFSLIDE at the door: open=%s, leaves displaced=%d" % [open1, n])
	if open1 == "" or n != 1: fails += 1
	# 4. hysteresis: 5.5 m out is past the open radius but inside the close radius, so it must stay open
	var mid: Vector3 = dp + Vector3(0, 0, 5.5)
	var open2: String = d.call("leaf_update", mid)
	print("LEAFSLIDE at 5.5 m: open=%s (must still be %s)" % [open2, open1])
	if open2 != open1: fails += 1
	# and past the close radius it lets go
	var far: Vector3 = dp + Vector3(0, 0, 8.0)
	var open3: String = d.call("leaf_update", far)
	print("LEAFSLIDE at 8.0 m: open='%s' (must be empty)" % open3)
	if open3 != "": fails += 1
	print("LEAFSLIDE %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)
