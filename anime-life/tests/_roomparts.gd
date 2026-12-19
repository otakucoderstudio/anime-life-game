# WHAT THE CAFE ROOM IS MADE OF. One list of every mesh under the room, with its material, so the 0.85 shade can be
# applied to walls, floor and ceiling only - and so it is visible which meshes are the kit's and which are ours.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await process_frame
	m.enter("cafe", Vector3(9.6, 0.0, -4.0))
	for i: int in 30: await process_frame
	var room = m.interior
	print("PARTS shell=%s" % str(room.shell))
	var n := 0
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var mat: Material = g.material_override
		if mat == null and g.mesh != null and g.mesh.get_surface_count() > 0: mat = g.mesh.surface_get_material(0)
		var kind := "none"
		var emis := ""
		if mat is StandardMaterial3D:
			kind = "std"
			var s := mat as StandardMaterial3D
			if s.emission_enabled: emis = " EMISSIVE"
		elif mat is ShaderMaterial:
			kind = "shader:" + String((mat as ShaderMaterial).shader.resource_path).get_file()
		var ab: AABB = g.mesh.get_aabb() if g.mesh != null else AABB()
		print("PARTS %-34s %-22s ovr=%s size=%s%s" % [String(g.name), kind, str(g.material_override != null), str(ab.size.snapped(Vector3(0.01,0.01,0.01))), emis])
		n += 1
	print("PARTS total=%d" % n)
	quit(0)
