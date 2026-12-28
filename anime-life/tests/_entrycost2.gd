# THE THREE NUMBERS MAIN ASKED FOR, plus the one that says the build is not at the door.
# INSTRUMENT: Time.get_ticks_usec around each call, CPU only, no render loop, so blind to GPU upload and first draw.
# Every number here is a lower bound on what the player feels.
extends SceneTree
var m: Node
func _floor_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 3.0, p.z), Vector3(p.x, p.y - 3.0, p.z))
	q.collide_with_areas = false
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3).y if not r.is_empty() else -99.0
func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var doors: Array = m.get("doors")
	var h2: Dictionary = {}
	var h4: Dictionary = {}
	for dr in doors:
		if String(dr.get("kind", "")) == "et_house_2_int" and h2.is_empty(): h2 = dr
		if String(dr.get("kind", "")) == "et_house_4_int" and h4.is_empty(): h4 = dr
	# 1 the streaming cost: the build itself, done on the street
	var a0 := Time.get_ticks_usec()
	m.call("_prebuild_seamless", h2)
	var a1 := Time.get_ticks_usec()
	for i in 6: await process_frame
	print("COST2 prebuild on the street (house2):      %.2f ms   [the frame that lands before the door]" % [float(a1 - a0) / 1000.0])
	# 2 first entry after a prebuild - must be under 16.67
	var b0 := Time.get_ticks_usec()
	m.call("_enter_seamless", h2)
	var b1 := Time.get_ticks_usec()
	for i in 6: await process_frame
	var it = m.get("interior")
	print("COST2 FIRST entry after prebuild (house2):  %.2f ms   children %d  floor y %.4f" % [float(b1 - b0) / 1000.0, (it as Node).get_child_count(), _floor_at(Vector3(247.5, 0.0, -101.5))])
	# 3 second entry, after walking out - must be under 5
	m.call("exit_interior")
	for i in 6: await process_frame
	var c0 := Time.get_ticks_usec()
	m.call("_enter_seamless", h2)
	var c1 := Time.get_ticks_usec()
	for i in 6: await process_frame
	print("COST2 SECOND entry, same house:             %.2f ms   floor y %.4f" % [float(c1 - c0) / 1000.0, _floor_at(Vector3(247.5, 0.0, -101.5))])
	m.call("exit_interior")
	for i in 6: await process_frame
	# 4 a different house, cold: this is what entering at the threshold would cost if nothing prebuilt
	var d0 := Time.get_ticks_usec()
	m.call("_enter_seamless", h4)
	var d1 := Time.get_ticks_usec()
	for i in 6: await process_frame
	print("COST2 COLD entry, no prebuild (house4):     %.2f ms   [the cost the prebuild exists to keep off the door]" % [float(d1 - d0) / 1000.0])
	m.call("exit_interior")
	for i in 6: await process_frame
	# 5 and the room a second lot names is not the first lot's room
	var e0 := Time.get_ticks_usec()
	m.call("_prebuild_seamless", h4)
	var e1 := Time.get_ticks_usec()
	m.call("_enter_seamless", h4)
	var e2 := Time.get_ticks_usec()
	for i in 6: await process_frame
	print("COST2 house4 prebuild %.2f ms then entry %.2f ms, room at %s" % [float(e1 - e0) / 1000.0, float(e2 - e1) / 1000.0, str((m.get("interior") as Node3D).global_position)])
	quit()
