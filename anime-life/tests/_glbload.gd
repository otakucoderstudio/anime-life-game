# COLD GLB LOAD, ONE KIT PER PROCESS. A resource loaded once is cached for the life of the process, so a cold read
# needs a fresh process per kit. Time is taken around the load() call only, in microseconds, and the file's size is
# printed beside it so the number can be read against what was loaded.
extends SceneTree
func _initialize() -> void:
	var kit := OS.get_environment("KIT")
	var path := "res://assets/models/easttown/interiors/%s.glb" % kit
	var f := FileAccess.open("res://assets/models/easttown/interiors/%s.glb" % kit, FileAccess.READ)
	var size := f.get_length() if f != null else -1
	if f != null: f.close()
	var t0 := Time.get_ticks_usec()
	var r = load(path)
	var t1 := Time.get_ticks_usec()
	var ok := r != null
	var tris := 0
	if ok:
		var mesh: Mesh = null
		var inst: Node = (r as PackedScene).instantiate() if r is PackedScene else (r as Node)
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh != null and mesh == null: mesh = mi.mesh
		if mesh != null:
			for s in mesh.get_surface_count():
				var idx = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
				if idx != null: tris += idx.size() / 3
		inst.free()
	print("GLBLOAD %-18s %8d bytes  load %.1f ms  loaded %s  first-mesh tris %d" % [kit, size, (t1 - t0) / 1000.0, str(ok), tris])
	quit()
