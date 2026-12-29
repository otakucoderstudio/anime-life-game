extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var ff = m.get("far_field")
	var em: Dictionary = ff.get("et_enter")
	print("ETENTER et_enter %s  leaf records %d" % [str(em), (ff.get("et_leaf") as Array).size()])
	quit()
