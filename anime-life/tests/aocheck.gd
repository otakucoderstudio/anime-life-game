extends SceneTree
const InteriorAO := preload("res://world/interior_ao.gd")
# Does the build-time bake say the same thing as the runtime bake it replaces?
#
# Two questions, and the second one is the one that decides:
#   1. Do the baked values match a fresh runtime bake of the same room, vertex for vertex?
#   2. Does the room render the same frame with the bake swapped in as it does with the runtime bake, shot in the
#      same session with nothing else changed?
#
# The second question has to be answered in one session. The world runs a clock, so a frame shot tonight and a
# frame shot this morning differ in the light long before the bake has anything to do with it: comparing those
# two would measure the time of day and call it a bake error.
#
#   timeout 110 xvfb-run -a -s "-screen 0 1280x720x24" Godot_v4.3-stable_linux.x86_64 --path anime-life \
#     --rendering-driver opengl3 --resolution 1280x720 -s tests/aocheck.gd
const RAYS := 24
const RADIUS := 0.85
const AO_FLOOR := 0.40
const DIR := "res://assets/models/easttown/interiors/et_house_1_int.ao"
var m: Node
var org := Vector3.ZERO
var cam: Camera3D
var meshes: Array = []      # [MeshInstance3D, key, source mesh, baked mesh]
var mats: Array = []

func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	for c in m.find_children("*", "CanvasLayer", true, false): c.visible = false
	var man = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/manifest.json"))
	if typeof(man) != TYPE_DICTIONARY:
		print("AO CHECK no manifest at %s, nothing to check" % DIR); quit(1); return
	var entries := {}
	for e in man.meshes:
		if bool(e.get("baked", false)): entries[String(e.key)] = e
	# the loader kept what it replaced, so both sides of the comparison can be built from the same mesh
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or not m3.has_meta("ao_source_mesh"): continue
		var key := InteriorAO._key_for(m3)
		if not entries.has(key): continue
		meshes.append([m3, key, m3.get_meta("ao_source_mesh") as Mesh, m3.mesh])
	# 1. vertex for vertex: a fresh runtime bake of her original mesh against the artefact on disk
	var worst := 0.0
	var worst_key := ""
	for row in meshes:
		var m3: MeshInstance3D = row[0]
		var key: String = row[1]
		var ref := _runtime_baked(m3, row[2] as Mesh)
		var got: Mesh = row[3]
		var key_worst := 0.0
		var sum := 0.0
		var n := 0
		var over := 0
		for s in ref.get_surface_count():
			var a: PackedColorArray = ref.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
			var b: PackedColorArray = got.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
			if a.size() != b.size():
				print("AO CHECK %s surface %d: %d vs %d vertices" % [key, s, a.size(), b.size()]); break
			for i in a.size():
				var d: float = absf(a[i].a - b[i].a)
				key_worst = maxf(key_worst, d)
				if d > 0.002: over += 1
				sum += d; n += 1
				if absf(a[i].r - b[i].r) > 0.0001 or absf(a[i].g - b[i].g) > 0.0001 or absf(a[i].b - b[i].b) > 0.0001:
					key_worst = maxf(key_worst, 1.0)
		print("AO CHECK %-34s %5d verts  max|dA|=%.6f mean|dA|=%.6f  over0.002=%d" % [key, n, key_worst, (sum / float(maxi(n, 1))), over])
		if key_worst > worst: worst = key_worst; worst_key = key
	print("AO CHECK worst %s max|dA|=%.6f over %d meshes" % [worst_key, worst, meshes.size()])
	# 2. the frame, both ways, in this session with nothing else changed
	cam = Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0; cam.fov = 70.0
	for pair in [["05", Vector3(-1.90, 2.10, 0.90), Vector3(1.40, 1.20, 0.90)], ["07", Vector3(1.85, 4.98, 2.20), Vector3(1.85, 2.20, -0.60)]]:
		cam.global_position = org + (pair[1] as Vector3)
		cam.look_at(org + (pair[2] as Vector3), Vector3.UP)
		cam.make_current()
		for row in meshes: (row[0] as MeshInstance3D).mesh = _runtime_baked(row[0] as MeshInstance3D, row[2] as Mesh)
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/downloads/check-%s-runtime.png" % pair[0])
		for row in meshes: (row[0] as MeshInstance3D).mesh = row[3]
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/downloads/check-%s-baked.png" % pair[0])
		print("AO CHECK shot %s runtime+baked" % pair[0])
	print("AO CHECK done")
	quit()

func _runtime_baked(mi: MeshInstance3D, src: Mesh) -> ArrayMesh:
	var arrs: Array = []
	for s in src.get_surface_count(): arrs.append(src.surface_get_arrays(s))
	var src_mat: Material = null
	if src is PrimitiveMesh: src_mat = (src as PrimitiveMesh).material
	var gt := mi.global_transform
	var space := mi.get_world_3d().direct_space_state
	var selfex: Array = []
	for ch in mi.get_children():
		if ch is CollisionObject3D: selfex.append((ch as CollisionObject3D).get_rid())
	var out := ArrayMesh.new()
	for s in arrs.size():
		var arr: Array = arrs[s]
		var vpos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var vnrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var srccol := PackedColorArray()
		if arr[Mesh.ARRAY_COLOR] != null: srccol = arr[Mesh.ARRAY_COLOR]
		var mat: Material = src.surface_get_material(s)
		if mat == null: mat = src_mat
		var base := Color(1, 1, 1, 1)
		if mat is StandardMaterial3D: base = (mat as StandardMaterial3D).albedo_color
		var cols := PackedColorArray(); cols.resize(vpos.size())
		for i in vpos.size():
			var wp: Vector3 = gt * vpos[i]
			var wn: Vector3 = (gt.basis * vnrm[i]).normalized()
			var hits := 0
			var basis := _basis(wn)
			for r in RAYS:
				var ang := TAU * float(r) / float(RAYS)
				var tilt := 0.9 * float((r % 5) + 1) / 5.0
				var d: Vector3 = (wn + (basis[0] * cos(ang) + basis[1] * sin(ang)) * tilt).normalized()
				var q := PhysicsRayQueryParameters3D.create(wp + wn * 0.012, wp + wn * 0.012 + d * RADIUS)
				if selfex.size() > 0: q.exclude = selfex
				var h: Dictionary = space.intersect_ray(q)
				if not h.is_empty() and (h.position as Vector3).distance_to(wp) > 0.02: hits += 1
			var ao: float = clamp(1.0 - float(hits) / float(RAYS) * 1.15, AO_FLOOR, 1.0)
			var t: float = clamp((wp.y - org.y - 0.26) / (3.38 - 0.26), 0.0, 1.0)
			var v: float = clamp(ao * lerp(0.62, 1.0, t), AO_FLOOR, 1.0)
			var c := base
			if srccol.size() == vpos.size(): c = srccol[i]
			cols[i] = Color(c.r, c.g, c.b, v)
		var newarr := []; newarr.resize(Mesh.ARRAY_MAX)
		for k in Mesh.ARRAY_MAX: newarr[k] = arr[k]
		newarr[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, newarr)
		if mat != null: out.surface_set_material(s, mat)
	return out

func _basis(n: Vector3) -> Array:
	var up := Vector3.UP if abs(n.y) < 0.9 else Vector3.RIGHT
	var a := n.cross(up).normalized()
	var b := n.cross(a).normalized()
	return [a, b, n]
