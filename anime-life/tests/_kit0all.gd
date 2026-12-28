# DO ALL SIX EAST TOWN ROOMS BUILD, OR ONLY KIT 0? And when one fails, how far did it get: was the room node added, did
# the shell load, how many children exist. The result decides whether this is one asset or the whole kit family.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	for kit in 6:
		var kind := "et_house_%d_int" % (kit + 1)
		if not m.interior_specs.has(kind):
			print("ALLROOMS %s: not in interior_specs" % kind); continue
		var spec: Dictionary = m.interior_specs[kind]
		var it = load("res://world/interior.gd").new()
		m.add_child(it)
		var g := String(spec.get("glb", ""))
		print("ALLROOMS %s glb=%s exists=%s raw=%s" % [kind, g, str(ResourceLoader.exists(g)), str(spec.get("raw", false))])
		var ok: bool = it.build(kind, spec, m.colliders)
		var kids: int = it.get_child_count()
		var shell_ok := it.shell != null and is_instance_valid(it.shell)
		print("ALLROOMS %-18s build=%s children=%d shell=%s" % [kind, str(ok), kids, str(shell_ok)])
		it.queue_free()
		await process_frame
	quit()
