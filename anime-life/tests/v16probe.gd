extends SceneTree
# The quiet source-side line, on v16 before anything is baked: how many vertices carry her lit flag in COLOR_0 alpha,
# how many records, whether TEXCOORD_0 is present, and whether the positions hash the same way the loader will key them.
func _initialize() -> void:
	var AO = load("res://world/interior_ao.gd")
	var inst: Node3D = (load("res://assets/models/easttown/interiors/_v16_probe.glb") as PackedScene).instantiate()
	root.add_child(inst)
	for i in 4: await process_frame
	var meshes: Array = []
	if inst is MeshInstance3D: meshes.append(inst)
	meshes.append_array(inst.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		for s in m3.mesh.get_surface_count():
			var a := m3.mesh.surface_get_arrays(s)
			var v := a[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var cc = a[Mesh.ARRAY_COLOR]
			var uv = a[Mesh.ARRAY_TEX_UV]
			var below := 0
			var lit := 0
			if cc != null:
				for c in (cc as PackedColorArray):
					if (c as Color).a < 0.05: below += 1
					if (c as Color).a > 0.3: lit += 1
			print("V16 %s surface %d: %d verts, UV %s, alpha<0.05 %d, lit>0.3 %d, floor share %.3f, pos_hash %s" % [
				String(m3.name), s, v.size(), str(uv != null), below, lit,
				float(below) / maxf(1.0, float(v.size())), AO.pos_hash(m3.mesh).substr(0, 12)])
	quit()
