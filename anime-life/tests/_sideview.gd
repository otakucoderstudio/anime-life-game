extends SceneTree
# Render one shell from the side, so a drawn window can be seen or not seen. GLB path and camera side come from the
# environment: GLB=res://..., SIDE=xneg|xpos, OUT=/downloads/name.png, Y=eye height, DIST=metres from the wall plane.
func _initialize() -> void:
	var glb := OS.get_environment("GLB")
	var side := OS.get_environment("SIDE")
	var out := OS.get_environment("OUT")
	var eye := float(OS.get_environment("Y")) if OS.get_environment("Y") != "" else 2.2
	var dist := float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 11.0
	if glb == "" or out == "": print("SIDEVIEW need GLB and OUT"); quit(2); return
	var ps: PackedScene = load(glb) if ResourceLoader.exists(glb) else null
	var inst: Node3D = null
	if ps != null:
		inst = ps.instantiate()
	else:
		# a freshly written .glb has no .import yet, so read it through the glTF document instead of the resource loader
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		var e2 := doc.append_from_file(ProjectSettings.globalize_path(glb), st)
		if e2 != OK: print("SIDEVIEW could not load " + glb + " err %d" % e2); quit(3); return
		inst = doc.generate_scene(st)
		print("SIDEVIEW loaded " + glb + " through GLTFDocument (no import yet)")
	if inst == null: print("SIDEVIEW empty scene for " + glb); quit(3); return
	root.add_child(inst)
	var lo := Vector3(1e9, 1e9, 1e9); var hi := Vector3(-1e9, -1e9, -1e9)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D)
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for p in v:
				var w: Vector3 = m.global_transform * p
				lo = Vector3(min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z))
				hi = Vector3(max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z))
	print("SIDEVIEW bbox x %.4f..%.4f y %.4f..%.4f z %.4f..%.4f" % [lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	var cz: float = (lo.z + hi.z) * 0.5
	var cam := Camera3D.new()
	cam.fov = 60.0; cam.near = 0.05; cam.far = 400.0
	var x: float = (hi.x + dist) if side == "xpos" else (lo.x - dist)
	cam.look_at_from_position(Vector3(x, eye, cz), Vector3((lo.x + hi.x) * 0.5, eye, cz), Vector3.UP)
	root.add_child(cam)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.68, 0.76)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.92, 0.93, 0.95)
	e.ambient_light_energy = 0.9
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-38, -35, 0)
	root.add_child(sun)
	cam.current = true
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out)
	print("SIDEVIEW wrote %s %dx%d" % [out, img.get_width(), img.get_height()])
	quit()
