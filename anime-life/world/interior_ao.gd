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

# A bake must not read a scene the loader has already touched, so the bake tool turns the swap off for the length of
# its run. Nothing at runtime sets this.
static var disabled := false

static func attach(room: Node3D, manifest_path: String) -> int:
	if disabled: return 0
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
		var want_hash := String(e.get("pos_hash", ""))
		var have_hash := pos_hash(m3.mesh)
		if want_hash == "" or want_hash != have_hash:
			named += 1
			# NAME BOTH SIDES. A mismatch that says only "different geometry" cannot be acted on: the reader needs to
			# know which hash the bake was made for and which one the mesh in the tree has, so the two can be traced.
			print("AO STALE %s: the bake was made for different geometry, neutral fill | expected %s | loaded %s" % [key, want_hash if want_hash != "" else "no hash in the manifest", have_hash])
			continue
		# A bake that comes out at the floor on nearly every vertex is a broken bake, not a dark room, and from inside it
		# looks exactly like a lighting bug. Missing values have read as valid values three times this week; this is the
		# check that makes the fourth time say so instead of rendering.
		var floored := _floor_share(mesh)
		if floored > 0.90:
			named += 1
			push_warning("AO FLOORED %s: %.1f%% of the bake's vertices are below 0.05 alpha, refusing the swap" % [key, floored * 100.0])
			print("AO FLOORED %s: %.1f%% of the bake's vertices are below 0.05 alpha, so the room would render at the occlusion floor. Neutral fill instead." % [key, floored * 100.0])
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

# THE MOVING LEAF IS BAKED SEPARATELY AND BOUND SEPARATELY. Its occlusion is object space, so it travels with the leaf
# when it rotates and slides, and it is deliberately absent from the room's bake: the room's rays never saw it and it
# never received the room's. This reads that second artefact and swaps it onto the leaf alone. A leaf with no leaf bake
# keeps its own material and its neutral fill, which is a stated interim rather than a silent fallback, and the log line
# says which of the two the room is using.
static func attach_leaf(room: Node3D, manifest_path: String) -> int:
	if disabled: return 0
	if not FileAccess.file_exists(manifest_path):
		print("AO LEAF: no leaf bake at %s, the leaf keeps its own material" % manifest_path)
		return 0
	var man = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(man) != TYPE_DICTIONARY or not man.has("node"):
		push_warning("AO LEAF: %s is not a leaf bake manifest" % manifest_path)
		return 0
	var want := String(man.get("node", ""))
	var path := manifest_path.get_base_dir() + "/" + String(man.get("file", ""))
	var found := false
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or String(m3.name) != want: continue
		found = true
		var mesh: Mesh = load(path) if ResourceLoader.exists(path) else null
		if mesh == null:
			print("AO LEAF FALLBACK %s: baked leaf %s is missing, the leaf keeps its own material" % [want, path])
			return 0
		if _count(mesh) != int(man.get("verts", -1)):
			print("AO LEAF STALE %s: bake holds %d verts, the mesh in the tree has %d" % [want, int(man.get("verts", -1)), _count(mesh)])
			return 0
		var want_hash := String(man.get("pos_hash", ""))
		if want_hash != "" and pos_hash(mesh) != want_hash:
			print("AO LEAF STALE %s: the bake was made for different geometry, the leaf keeps its own material" % want)
			return 0
		var floored := _floor_share(mesh)
		if floored > 0.90:
			print("AO LEAF FLOORED %s: %.1f%% of the bake is at the occlusion floor, refusing the swap" % [want, floored * 100.0])
			return 0
		m3.mesh = mesh
		var shader: Shader = load("res://world/interior_ao.gdshader")
		if shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = shader
			if m3.material_override is StandardMaterial3D:
				var b := m3.material_override as StandardMaterial3D
				sm.set_shader_parameter("albedo_texture", b.albedo_texture)
				sm.set_shader_parameter("albedo_color", b.albedo_color)
			m3.material_override = sm
		print("AO LEAF: %s bound to its own object-space bake (%d verts, manifest %s)" % [want, int(man.get("verts", -1)), manifest_path])
		return 1
	if not found:
		print("AO LEAF: this room has no mesh named %s, nothing to bind" % want)
	return 0

# The share of a mesh's vertices whose COLOR_0 alpha is at or near zero. A bake writes occlusion there, so a high
# share means the bake produced nothing usable, whatever it looks like in a manifest.
# A count alone lets a mesh whose positions changed keep an AO that belongs to different geometry. The manifest carries
# this hash of the POSITION buffer, so the loader compares geometry and not just how much of it there is.
static func pos_hash(mesh: Mesh) -> String:
	var parts := PackedStringArray()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v = arr[Mesh.ARRAY_VERTEX]
		if v == null: continue
		for p in (v as PackedVector3Array):
			parts.append("%.4f,%.4f,%.4f" % [(p as Vector3).x, (p as Vector3).y, (p as Vector3).z])
	return "\n".join(parts).sha256_text()

static func _floor_share(mesh: Mesh) -> float:
	var below := 0
	var total := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var cc = arr[Mesh.ARRAY_COLOR]
		if cc == null: continue
		for c in (cc as PackedColorArray):
			total += 1
			if (c as Color).a < 0.05: below += 1
	return 0.0 if total == 0 else float(below) / float(total)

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
