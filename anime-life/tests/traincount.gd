extends SceneTree
# What a train car costs in draws: per car, the surfaces it draws and how many DISTINCT materials those surfaces use.
# If surfaces outnumber materials, a per-car per-material merge is possible; if they are equal, it is not.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	for tn in ["Train", "TrainNorth", "RailSouth", "TrainSouth"]:
		var t: Node = m.get_node_or_null(tn)
		if t == null: continue
		print("TRAINCOUNT %s children=%d" % [tn, t.get_child_count()])
		for car in t.get_children():
			var surfaces := 0; var mats := {}; var nodes := 0
			for g in (car as Node).find_children("*", "MeshInstance3D", true, false):
				var mi := g as MeshInstance3D
				if mi.mesh == null: continue
				nodes += 1
				for s in mi.mesh.get_surface_count():
					surfaces += 1
					var mat = mi.mesh.surface_get_material(s)
					if mat == null: mat = mi.material_override
					mats[mat.get_instance_id() if mat != null else 0] = true
			if surfaces > 0: print("TRAINCOUNT   car=%s mesh_nodes=%d surfaces=%d distinct_materials=%d" % [String(car.name), nodes, surfaces, mats.size()])
	quit()
