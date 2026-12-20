# WHICH TOP-LEVEL NODE IS WHICH. The patch instrument names nodes the engine auto-named (@Node3D@5356); this prints the id, the
# name and the child count of every child of main so that id can be read back as a name.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	for c in m.get_children():
		var n3 := c as Node3D
		print("KID id=%d name='%s' class=%s kids=%d pos=%s" % [c.get_instance_id(), String(c.name), c.get_class(), c.get_child_count(), str(n3.global_position) if n3 != null else "-"])
	quit(0)
