extends SceneTree
# Does the floor guard see what it should? A positive case (her shell, 98% of it at alpha 0) and a negative case (a
# real bake, which must NOT be flagged) through the same function the loader uses.
func _initialize() -> void:
	var guard = load("res://world/interior_ao.gd")
	var shell: Node3D = (load("res://assets/models/easttown/et_house_4_green_bungalow.glb") as PackedScene).instantiate()
	root.add_child(shell)
	for i in 3: await process_frame
	for mi in shell.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var f: float = guard._floor_share(m3.mesh)
		print("GUARD source %s: %.1f%% at the floor, guard %s" % [String(m3.name), f * 100.0, "FIRES" if f > 0.90 else "silent"])
	var dir := DirAccess.open("res://assets/models/easttown/interiors/et_house_1_int.ao")
	if dir == null: print("GUARD no bake directory"); quit(1); return
	for f in dir.get_files():
		if not String(f).ends_with(".res"): continue
		var mesh: Mesh = load("res://assets/models/easttown/interiors/et_house_1_int.ao/" + String(f))
		if mesh == null: continue
		var share: float = guard._floor_share(mesh)
		print("GUARD bake %s: %.1f%% at the floor, guard %s" % [String(f).substr(0, 40), share * 100.0, "FIRES" if share > 0.90 else "silent"])
	quit()
