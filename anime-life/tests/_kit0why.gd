extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var spec: Dictionary = m.interior_specs["et_house_1_int"]
	print("WHY glb exists: ", ResourceLoader.exists(String(spec.get("glb", ""))))
	print("WHY shell exists: ", ResourceLoader.exists(String(spec.get("shell_glb", ""))))
	print("WHY raw flag: ", spec.get("raw", false))
	var it = load("res://world/interior.gd").new()
	m.add_child(it)
	var ok: bool = it.build("et_house_1_int", spec, m.colliders)
	print("WHY build returned: ", ok)
	quit()
