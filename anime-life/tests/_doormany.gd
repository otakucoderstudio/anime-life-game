# TWO RESIDENTS, ONE DOOR, AND THE PLAYER BEHIND THEM. Also: for every building a resident could go into today, does the
# doorway photograph get taken from that building's own door?
extends SceneTree
func _kind_rooms(m) -> int:
	var n := 0
	for c in m.get_children():
		if str(c.get("kind")) == "cafe": n += 1
	return n
func _initialize() -> void:
	var q = root.get_node_or_null("Quality")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 150: await physics_frame
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("MANY no Pedestrians"); quit(1); return
	q.people = 3
	m.daynight.hour = 8.0
	for i: int in 400:
		m.daynight.hour = 8.0
		await physics_frame
		if ped.peds.size() == 8: break
	var lit := false
	var waited := 0
	while waited < 1400:
		m.daynight.hour = 8.0
		lit = true   # no photograph check in this run: the doorway picture is measured in tests/_doorphoto.gd
		await physics_frame
		waited += 1
		var ins := 0
		for p in ped.peds:
			if bool(p.get("inside", false)): ins += 1
		if ins >= 2: break
	var ins2 := 0
	for p in ped.peds:
		if bool(p.get("inside", false)): ins2 += 1
	print("MANY after %d frames: %d residents inside, cafe rooms %d" % [waited, ins2, _kind_rooms(m)])
	for i: int in 90: await process_frame
	var room = m.resident_rooms.get("cafe")
	if room == null: print("MANY no cafe room"); quit(1); return
	var kids := 0
	for c in room.get_children():
		if c is Node3D and not (c is MeshInstance3D) and not (c is StaticBody3D) and not (c is OmniLight3D): kids += 1
	print("MANY room children %d, door_tex %s, DoorView %s, DoorShade %s" % [room.get_child_count(), "set" if room.door_tex != null else "NULL", str(room.find_child("DoorView", true, false) != null), str(room.find_child("DoorShade", true, false) != null)])
	# THE PLAYER WALKS IN BEHIND THEM
	var dr := {}
	for d in m.doors:
		if str(d.get("kind")) == "cafe": dr = d; break
	m.enter("cafe", Vector3(float(dr.ret[0]), float(dr.ret[1]), float(dr.ret[2])))
	for i: int in 10: await process_frame
	print("MANY player entered: cafe rooms %d, interior is the residents' room %s" % [_kind_rooms(m), str(m.interior == room)])
	m.exit_interior()
	for i: int in 10: await process_frame
	print("MANY player left: cafe rooms %d, room valid %s, residents still in it %s" % [_kind_rooms(m), str(is_instance_valid(room)), str(room.get_child_count() > 0)])
	# EVERY OTHER BUILDING A RESIDENT COULD GO INTO: does its own doorway photograph get taken?
	for kind in ["ramen", "konbini", "pharmacy", "apartment_a", "cafe"]:
		var d2 := {}
		for d in m.doors:
			if str(d.get("kind")) == kind: d2 = d; break
		if d2.is_empty(): print("MANY %s: NO DOOR RECORD FOUND - finding" % kind); continue
		var at := Vector3(float(d2.p[0]), 0.35, float(d2.p[2]))
		var r2 = await m.resident_enter(kind, "res_salaryman", at)
		if r2 == null: print("MANY %s: room not built - finding" % kind); continue
		print("MANY %s: door found at (%.2f, %.2f), door_tex %s, DoorView %s, DoorShade %s" % [kind, at.x, at.z, "set" if r2.door_tex != null else "NULL", str(r2.find_child("DoorView", true, false) != null), str(r2.find_child("DoorShade", true, false) != null)])
	quit(0)
