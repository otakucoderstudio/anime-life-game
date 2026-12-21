# WHAT THE SHIPPING LOADER ACTUALLY READS. Loads the interior GLB the way the game does and prints the surface count, the
# triangle count and the AABB, so a walk result can be tied to the bytes in the tree rather than to a filename.
extends SceneTree
func _initialize() -> void:
	var n: Node = null
	if OS.get_environment("AL_GLB_RAW") == "1":
		var _d := GLTFDocument.new(); var _s := GLTFState.new()
		_d.append_from_file(ProjectSettings.globalize_path("res://assets/models/easttown/interiors/et_house_1_int.glb"), _s)
		n = _d.generate_scene(_s)
	else:
		n = (load("res://assets/models/easttown/interiors/et_house_1_int.glb") as PackedScene).instantiate()
	var tris := 0; var surfs := 0; var aabb := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			surfs += 1
			var arr: Array = m.surface_get_arrays(s)
			tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var ab: AABB = (mi as MeshInstance3D).global_transform * m.get_aabb()
			if first: aabb = ab; first = false
			else: aabb = aabb.merge(ab)
	print("H1MESH surfaces %d triangles %d aabb pos (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f)" % [surfs, tris, aabb.position.x, aabb.position.y, aabb.position.z, aabb.size.x, aabb.size.y, aabb.size.z])
	n.free()
	quit(0)
