# EVERY BUILDING A RESIDENT COULD GO INTO: does its own doorway photograph get taken, and does the room end up with a
# picture rather than the no-picture shade? No walking: resident_enter is called directly for each kind.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	for kind in ["cafe", "ramen", "konbini", "pharmacy", "apartment_a"]:
		var d2 := {}
		for d in m.doors:
			if str(d.get("kind")) == kind: d2 = d; break
		if d2.is_empty(): print("PHOTO %s: NO DOOR RECORD - finding" % kind); continue
		var at := Vector3(float(d2.p[0]), 0.35, float(d2.p[2]))
		var r2 = await m.resident_enter(kind, "res_salaryman", at)
		if r2 == null: print("PHOTO %s: room not built - finding" % kind); continue
		print("PHOTO %s: door at (%.2f, %.2f), door_tex %s, DoorView %s, DoorShade %s" % [kind, at.x, at.z, "set" if r2.door_tex != null else "NULL", str(r2.find_child("DoorView", true, false) != null), str(r2.find_child("DoorShade", true, false) != null)])
	quit(0)
