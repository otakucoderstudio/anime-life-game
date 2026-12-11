extends SceneTree
# Why does the train cost ~20 ms for ~23k triangles? Draw calls, meshes, materials, shadow casters, and the frame
# with the shadow pass off.
var m
var cam
var train
var sun
func _w(n: int) -> void:
	for i in n: await process_frame
func _stats() -> String:
	return "draws=%d objects=%d prims=%d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
func _ms(frames: int) -> float:
	await _w(8)
	var t0 := Time.get_ticks_usec()
	for i in frames: await _w(1)
	return float(Time.get_ticks_usec() - t0) / float(frames) / 1000.0
func _initialize():
	m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	await _w(20)
	cam = m.player.cam
	cam.top_level = true; cam.far = 900.0; cam.fov = 60
	m.player.set_physics_process(false)
	cam.global_position = Vector3(2.0, 2.60, -32.0)
	cam.look_at(Vector3(7.0, 0.20, -8.0), Vector3.UP)
	cam.current = true
	for i in 6: await _w(1)
	train = m.get_node_or_null("Train")
	for n in m.get_children():
		if n is DirectionalLight3D: sun = n
	# inventory of the train
	var meshes := 0; var mats := 0; var casters := 0; var tris := 0
	var matset := {}
	if train != null:
		for g in train.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			meshes += 1
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: casters += 1
			var mi := gi as MeshInstance3D
			if mi == null or mi.mesh == null: continue
			for s in mi.mesh.get_surface_count():
				var mm: Material = mi.mesh.surface_get_material(s)
				if mm != null: matset[mm.get_instance_id()] = true
				var arr: Array = mi.mesh.surface_get_arrays(s)
				if arr.size() > 2 and arr[Mesh.ARRAY_INDEX] != null: tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null: tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	print("TC train inventory: meshes=%d materials=%d shadow_casters=%d triangles=%d" % [meshes, matset.size(), casters, tris])
	var base := await _ms(40)
	print("TC baseline      %.2f ms  %s" % [base, _stats()])
	train.visible = false
	var no_train := await _ms(40)
	print("TC train hidden  %.2f ms (delta %+.2f)  %s" % [no_train, no_train - base, _stats()])
	if sun != null:
		var was: bool = sun.shadow_enabled
		sun.shadow_enabled = false
		var no_shadow := await _ms(40)
		print("TC shadows off (train still hidden) %.2f ms (delta %+.2f)  %s" % [no_shadow, no_shadow - base, _stats()])
		train.visible = true
		var shadow_only := await _ms(40)
		print("TC shadows off (train back)        %.2f ms (delta %+.2f)  %s" % [shadow_only, shadow_only - base, _stats()])
		sun.shadow_enabled = was
	quit()
