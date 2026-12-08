extends SceneTree
# Where the town's lot draws go. Towers and massing boxes are baked into 40 m cell meshes in district.gd (line ~385), so
# this counts what is left as individual mesh nodes: the shopfronts, the doors and the LOD meshes, with their surfaces and
# the distinct materials the whole set uses. Counts only, changes nothing.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var lots: Node = null
	for n in m.district.get_children(): if String(n.name) == "Lots": lots = n; break
	var all := lots.find_children("*", "MeshInstance3D", true, false)
	var cells := 0; var cell_draws := 0; var singles := 0; var single_draws := 0
	var mats := {}; var by_kind := {}
	for ch in all:
		var mi := ch as MeshInstance3D
		var me: Mesh = mi.mesh
		if me == null: continue
		var surfaces := me.get_surface_count()
		var nm := String(mi.name)
		if nm.begins_with("Blocks_"):
			cells += 1; cell_draws += surfaces; continue
		singles += 1; single_draws += surfaces
		var kind := nm.get_slice("_", 0)
		by_kind[kind] = int(by_kind.get(kind, 0)) + surfaces
		for s in surfaces:
			var mat = me.surface_get_material(s)
			if mat == null: mat = mi.material_override
			mats[mat.get_instance_id() if mat != null else 0] = true
	print("TOWERCOUNT merged_cells=%d cell_draws=%d single_mesh_nodes=%d single_draws=%d distinct_materials=%d" % [cells, cell_draws, singles, single_draws, mats.size()])
	var arr := []
	for k in by_kind: arr.append([by_kind[k], k])
	arr.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(12, arr.size()): print("TOWERCOUNT   draws=%d kind=%s" % [arr[i][0], arr[i][1]])
	quit()
