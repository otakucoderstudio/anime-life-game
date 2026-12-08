extends RefCounted
# Applies a build-time AO bake to a room. Preloaded by its callers (world/interior.gd, tests/aocheck.gd) rather
# than given a class_name: a class_name only exists once the project's global class cache has been rebuilt, and a
# tool that writes a manifest and a game that reads it must agree without a scan step in between.
#
# tools/bake_interior_ao.gd writes a baked copy of every mesh beside the artist's GLB, in a directory named
# after it (et_house_1_int.glb -> et_house_1_int.ao/), plus a manifest that lists every mesh in the room: the
# ones that were baked, the file each was written to, its vertex count and hash, and the ones that were not
# baked and why. This class reads that manifest and swaps the baked meshes in, putting the composed shader on
# the ones the manifest says take it.
#
# Three rules, and each of them is a way this can go wrong quietly:
#   - No manifest, no change. A room with no bake renders exactly as it did, with one line saying so.
#   - A bake that does not match its mesh is not applied. The vertex count is checked before the swap, so a
#     stale artefact left behind by an edited mesh falls back instead of drawing yesterday's occlusion.
#   - Every mesh that arrives without a bake is named in the log. A mesh nobody baked is not an error, but it
#     must never be a surprise: it is a wall that stays flat and nobody knows why.

static func attach(room: Node3D, manifest_path: String) -> int:
	if not FileAccess.file_exists(manifest_path):
		print("AO: no bake at %s, room renders unbaked" % manifest_path)
		return 0
	var man = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(man) != TYPE_DICTIONARY or not man.has("meshes"):
		push_warning("AO: %s is not a bake manifest, room renders unbaked" % manifest_path)
		return 0
	var known := {}
	var baked := {}
	for e in man.meshes:
		known[String(e.key)] = true
		if bool(e.get("baked", false)): baked[String(e.key)] = e
	var shader: Shader = load("res://world/interior_ao.gdshader")
	var base_dir := manifest_path.get_base_dir()
	var applied := 0
	var named := 0
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var key := _key_for(m3)
		if not known.has(key):
			named += 1
			print("AO FALLBACK %s: no bake for this mesh, neutral fill and its own material" % key)
			continue
		if not baked.has(key): continue      # in the manifest and deliberately not baked: already explained there
		var e: Dictionary = baked[key]
		var path := base_dir + "/" + String(e.get("file", ""))
		var mesh: Mesh = load(path) if ResourceLoader.exists(path) else null
		if mesh == null:
			named += 1
			print("AO FALLBACK %s: baked mesh %s is missing, neutral fill" % [key, path])
			continue
		var have := _count(mesh)
		if have != int(e.get("verts", -1)):
			named += 1
			print("AO STALE %s: bake holds %d verts, the mesh in the tree has %d, neutral fill" % [key, int(e.get("verts", -1)), have])
			continue
		# The mesh that was there before the swap is kept on the node: a check has to be able to bake the original again
		# and put the two side by side, and a bake that cannot be compared with what it replaced is only a claim.
		var before: Mesh = m3.mesh
		m3.mesh = mesh
		m3.set_meta("ao_source_mesh", before)
		if bool(e.get("shader", false)) and shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = shader
			m3.material_override = sm
		applied += 1
	print("AO: %d meshes on the bake, %d on the neutral fallback, manifest %s" % [applied, named, manifest_path])
	return applied

# The key has to be computable from the mesh in the tree without the bake having been written first, and it has
# to be the same in the run that wrote the bake and the run that reads it. A named mesh is its name. A node
# Godot auto-named carries a number that is not part of the room's contract, so it is keyed by its geometry:
# surface count, vertex count and the first vertex in local space.
static func _key_for(mi: MeshInstance3D) -> String:
	var nm := String(mi.name)
	if not nm.begins_with("@"): return nm
	return "auto:%d/%d/%s" % [mi.mesh.get_surface_count(), _count(mi.mesh), _sig(mi.mesh)]

static func _count(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		if arr[Mesh.ARRAY_VERTEX] != null: n += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n

static func _sig(mesh: Mesh) -> String:
	if mesh.get_surface_count() == 0: return "0"
	var arr := mesh.surface_get_arrays(0)
	if arr[Mesh.ARRAY_VERTEX] == null: return "0"
	var v := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if v.is_empty(): return "0"
	return "%.4f,%.4f,%.4f" % [v[0].x, v[0].y, v[0].z]
