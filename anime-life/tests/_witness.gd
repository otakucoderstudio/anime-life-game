# THE WITNESSES FOR A SHARED BUILD PATH. konbini and ramen are the two rooms that already worked; this prints what they
# build into, so the same scene can be run against the old interior.gd and the new one and the two outputs compared
# character for character. Anything that differs is a behaviour change the spec keys were not supposed to make.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	for kind in ["konbini", "ramen"]:
		var spec: Dictionary = m.interior_specs[kind]
		var it = load("res://world/interior.gd").new()
		m.add_child(it)
		var ok: bool = it.build(kind, spec, m.colliders)
		await process_frame
		var meshes := 0
		for n in it.find_children("*", "MeshInstance3D", true, false):
			if (n as MeshInstance3D).mesh != null: meshes += 1
		var shapes := 0
		for n in it.find_children("*", "CollisionShape3D", true, false):
			shapes += 1
		print("WITNESS %s build=%s children=%d meshes=%d shapes=%d pos=%s shell_null=%s outer_null=%s" % [
			kind, str(ok), it.get_child_count(), meshes, shapes,
			"%s" % str(it.position), str(it.shell == null), str(it.outer_shell == null)])
		it.queue_free()
		await process_frame
	quit()
