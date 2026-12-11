extends SceneTree
# Vertex AO bake, runtime, for the level-1 stairwell. Per-vertex occlusion over the upper
# hemisphere, written into ARRAY_COLOR and multiplied into albedo. Plus a vertical gradient
# down the well. No realtime shadows, no extra lights.
var m: Node
var org: Vector3
var cam: Camera3D
var converted := {}
const RAYS := 24
const RADIUS := 0.85
const FLOOR_AO := 0.40

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	for c in m.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var t0 := Time.get_ticks_msec()
	var nverts := 0
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		if str(mi.name) in ["Contacts", "Junctions"]:
			converted[str(mi.name)] = true
			print("COMP %s left exactly as it is" % str(mi.name))
			continue
		if not (mi.mesh is ArrayMesh):
			var oldmat: Material = null
			if mi.mesh is PrimitiveMesh: oldmat = (mi.mesh as PrimitiveMesh).material
			var pa = mi.mesh.get_mesh_arrays()
			var pm2 := ArrayMesh.new()
			pm2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa)
			if oldmat != null: pm2.surface_set_material(0, oldmat)
			mi.mesh = pm2
			converted[str(mi.name)] = true
			print("COMP converted %s to ArrayMesh, material kept: %s" % [str(mi.name), str(oldmat)])
		nverts += _bake(mi)
	print("AO baked %d vertices in %d ms" % [nverts, Time.get_ticks_msec() - t0])
	var sh: Shader = load("res://tests/comp.gdshader")
	for mi2 in m.interior.find_children("*", "MeshInstance3D", true, false):
		if mi2.mesh == null: continue
		var texd := false
		if mi2.mesh is ArrayMesh and mi2.mesh.get_surface_count() > 0:
			var mm2: Material = (mi2.mesh as ArrayMesh).surface_get_material(0)
			if mm2 is StandardMaterial3D and (mm2 as StandardMaterial3D).albedo_texture != null: texd = true
		if converted.has(str(mi2.name)):
			print("COMP %s keeps its own material (was a primitive)" % str(mi2.name))
			continue
		if texd:
			print("COMP %s keeps its own textured material" % str(mi2.name))
			continue
		var sm := ShaderMaterial.new(); sm.shader = sh
		mi2.material_override = sm
	print("COMP shader applied")
	cam = Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0; cam.fov = 70.0
	cam.global_position = org + Vector3(-1.90, 2.10, 0.90)
	cam.look_at(org + Vector3(1.40, 1.20, 0.90), Vector3.UP)
	cam.make_current()
	await _frame("A-asis", "nothing hidden")
	var fg: Node = m.interior.find_child("FloorGrain", true, false)
	if fg != null:
		(fg as Node3D).visible = false
		await _frame("B-nofloorgrain", "FloorGrain hidden")
	else:
		print("ISO FloorGrain not found")
	var sh2: Node = m.interior.find_child("et_house_1_sand_shed_v2", true, false)
	if sh2 != null:
		(sh2 as Node3D).visible = false
		await _frame("C-noshell", "FloorGrain and the shell hidden")
	var ct: Node = m.interior.find_child("Contacts", true, false)
	var jn: Node = m.interior.find_child("Junctions", true, false)
	if ct != null: (ct as Node3D).visible = false
	if jn != null: (jn as Node3D).visible = false
	await _frame("D-nocontacts", "FloorGrain, shell, Contacts, Junctions hidden")
	print("ISO done")
	quit()

func _frame(tag: String, note: String) -> void:
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("/downloads/iso-%s.png" % tag)
	var sum := Vector3.ZERO; var n := 0
	for y in range(560, 700, 4):
		for x in range(320, 900, 4):
			var c := img.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b); n += 1
	sum /= float(n)
	print("ISO %-16s floor patch mean (%.3f, %.3f, %.3f)  [%s]" % [tag, sum.x, sum.y, sum.z, note])

func _grad(y: float) -> float:
	var t: float = clamp((y - 0.26) / (3.38 - 0.26), 0.0, 1.0)
	return lerp(0.62, 1.0, t)

func _bake(mi: MeshInstance3D) -> int:
	var am: ArrayMesh = mi.mesh
	var total := 0
	var space: PhysicsDirectSpaceState3D = mi.get_world_3d().direct_space_state
	for s in am.get_surface_count():
		var arr := am.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var srccol := PackedColorArray()
		if arr[Mesh.ARRAY_COLOR] != null: srccol = arr[Mesh.ARRAY_COLOR]
		var matbase := Color(1, 1, 1, 1)
		var smat: Material = am.surface_get_material(s)
		if smat is StandardMaterial3D: matbase = (smat as StandardMaterial3D).albedo_color
		if srccol.size() != verts.size():
			print("COMP %s surface %d has no COLOR_0: albedo from its material %s" % [str(mi.name), s, str(matbase)])
		var cols := PackedColorArray()
		cols.resize(verts.size())
		var gt: Transform3D = mi.global_transform
		for i in verts.size():
			var wp: Vector3 = gt * verts[i]
			var wn: Vector3 = (gt.basis * norms[i]).normalized()
			var hits := 0
			var basis := _basis(wn)
			for r in RAYS:
				var d: Vector3 = basis[r % 3] * 1.0
				# cosine-weighted-ish spread
				var ang := TAU * float(r) / float(RAYS)
				var tilt := 0.9 * float((r % 5) + 1) / 5.0
				d = (wn + (basis[0] * cos(ang) + basis[1] * sin(ang)) * tilt).normalized()
				var q := PhysicsRayQueryParameters3D.create(wp + wn * 0.006, wp + wn * 0.006 + d * RADIUS)
				var h: Dictionary = space.intersect_ray(q)
				if not h.is_empty() and (h.position as Vector3).distance_to(wp) > 0.02:
					hits += 1
			var ao: float = clamp(1.0 - float(hits) / float(RAYS) * 1.15, FLOOR_AO, 1.0)
			var g: float = _grad(wp.y - org.y)
			var v: float = clamp(ao * g, FLOOR_AO, 1.0)
			var base := matbase
			if srccol.size() == verts.size(): base = srccol[i]
			# AO goes in alpha and leaves the brown RGB exactly as she wrote it
			cols[i] = Color(base.r, base.g, base.b, v)
			total += 1
		var newarr := []
		newarr.resize(Mesh.ARRAY_MAX)
		for k in Mesh.ARRAY_MAX: newarr[k] = arr[k]
		newarr[Mesh.ARRAY_COLOR] = cols
		if arr[Mesh.ARRAY_COLOR] == null:
			print("COMP WARNING %s surface %d had no COLOR_0, baked neutral" % [str(mi.name), s])
		var mat: Material = am.surface_get_material(s)
		if mat is StandardMaterial3D:
			var sm: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
			sm.vertex_color_use_as_albedo = true
			mi.set_surface_override_material(s, sm)
		am.clear_surfaces()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, newarr)
	return total

func _basis(n: Vector3) -> Array:
	var up := Vector3.UP if abs(n.y) < 0.9 else Vector3.RIGHT
	var a := n.cross(up).normalized()
	var b := n.cross(a).normalized()
	return [a, b, n]
