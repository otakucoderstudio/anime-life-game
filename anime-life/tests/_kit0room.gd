# WHERE IS KIT 0'S ROOM NOW, AND HOW FAR MUST IT MOVE? One number, not an opinion: build et_house_1_int the way the
# game builds it, then print its origin, its world-space bounds and its floor, next to the shell doorway that would
# have to open onto it.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var kind := "et_house_1_int"
	var spec: Dictionary = m.interior_specs[kind]
	print("KIT0ROOM spec: ", spec)
	var it = load("res://world/interior.gd").new()
	m.add_child(it)
	var ok: bool = it.build(kind, spec, m.colliders)
	print("KIT0ROOM build ok: ", ok, "  origin ", it.global_position)
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var n := 0
	for node in it.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = lo.min(ab.position); hi = hi.max(ab.position + ab.size); n += 1
	print("KIT0ROOM %d mesh instances, world bounds x %.4f..%.4f  y %.4f..%.4f  z %.4f..%.4f" % [n, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	print("KIT0ROOM size %.4f x %.4f x %.4f (x,y,z)" % [hi.x - lo.x, hi.y - lo.y, hi.z - lo.z])
	# the shell it would have to sit inside: kit 0's doorway, measured
	var door := Vector3(269.9600, 0.5000, -99.0860)
	print("KIT0ROOM doorway sill y 0.5000, centre x 269.9600 z -99.0860, reveal inner face z -99.9620")
	print("KIT0ROOM delta to put the room's floor on the sill and its centre under the door: dy %.4f dx %.4f dz %.4f" % [door.y - lo.y, door.x - (lo.x + hi.x) * 0.5, -99.9620 - lo.z])
	quit()
