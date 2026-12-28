extends SceneTree
func _initialize() -> void:
	for kit in 6:
		var g := "res://assets/models/easttown/interiors/et_house_%d_int.glb" % (kit + 1)
		var ps = load(g)
		var inst = null
		if ps != null: inst = (ps as PackedScene).instantiate()
		print("LOAD %s exists=%s packed=%s inst=%s" % [g.get_file(), str(ResourceLoader.exists(g)), str(ps != null), str(inst != null)])
	quit()
