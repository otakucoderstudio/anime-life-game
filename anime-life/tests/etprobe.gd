extends SceneTree
var m: Node
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m.enter("school_classroom", Vector3(0, 0.1, -20))
	for i in 20: await physics_frame
	if m.interior == null: print("PROBE no interior"); quit(); return
	var org: Vector3 = m.interior.global_position
	print("PROBE kind=%s hx=%.2f hz=%.2f door_x=%.2f" % [m.inside_kind, m.interior.hx, m.interior.hz, m.interior.door_x])
	for nm in ["Junctions", "CeilingPool", "LampFixture", "FloorGrain", "Contacts"]:
		print("PROBE node %-12s %d" % [nm, m.interior.find_children(nm, "MeshInstance3D", true, false).size()])
	var rows := []
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		rows.append([ab.size.length(), (mi as Node).name, ab])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 6):
		print("PROBE mesh %-20s x[%6.2f..%6.2f] y[%6.2f..%6.2f] z[%6.2f..%6.2f] (local y %.2f..%.2f)" % [r[1], r[2].position.x, r[2].end.x, r[2].position.y, r[2].end.y, r[2].position.z, r[2].end.z, r[2].position.y - org.y, r[2].end.y - org.y])
	for l in m.interior.find_children("*", "OmniLight3D", true, false):
		var o := l as OmniLight3D
		print("PROBE light y=%.2f energy=%.2f range=%.2f" % [o.global_position.y - org.y, o.light_energy, o.omni_range])
	quit()
