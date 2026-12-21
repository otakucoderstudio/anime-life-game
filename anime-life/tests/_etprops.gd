# WHAT SITS ON THE EAST TOWN STREET, and what footprint it meets the ground with. Contact darkening has to be drawn per
# object, so this lists every mesh whose base is inside the lane band and prints its footprint and the height it starts at.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	p.teleport(Vector3(240.0, 0.1, -96.0))
	for i: int in 8: await process_frame
	var seen := {}
	var n := 0
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or not m3.is_visible_in_tree(): continue
		var ab: AABB = m3.global_transform * m3.mesh.get_aabb()
		var cx: float = (ab.position.x + ab.end.x) * 0.5
		var cz: float = (ab.position.z + ab.end.z) * 0.5
		if cx < 236.0 or cx > 286.0: continue
		if cz < -100.0 or cz > -92.0: continue
		if ab.size.x > 30.0 or ab.size.z > 30.0: continue
		var key := String(m3.name)
		if seen.has(key): continue
		seen[key] = true
		n += 1
		print("ETPROPS %-28s base y %6.3f  x %7.3f..%7.3f  z %7.3f..%7.3f  size %.2f x %.2f x %.2f" % [key, ab.position.y, ab.position.x, ab.end.x, ab.position.z, ab.end.z, ab.size.x, ab.size.y, ab.size.z])
	print("ETPROPS %d distinct meshes in the lane band" % n)
	quit(0)
