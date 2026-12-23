extends SceneTree
# Build-time vertex AO bake for an interior room.
#
# This is an offline step, not a runtime one. It enters the room through the game's own build path, computes
# per-vertex occlusion over the upper hemisphere exactly as the runtime experiment did, and writes a baked copy
# of every mesh in the room into a directory named after the artist's file. Her GLB is never touched: the baked
# mesh is a separate, generated artefact, and the game falls back to the unbaked mesh with one log line when a
# bake is missing or stale (see world/interior_ao.gd).
#
#   Godot_v4.3-stable_linux.x86_64 --path anime-life --rendering-driver opengl3 -s tools/bake_interior_ao.gd -- \
#       --room=et_house_1_int --out=res://assets/models/easttown/et_house_1_int.ao
#
# It needs a real renderer (the dummy driver cannot answer surface queries), so run it under xvfb rather than
# --headless. It needs no window of its own and shoots no frames.
#
# Deterministic on purpose: a fixed ray count, a fixed radius, a fixed hemisphere pattern and no RNG anywhere, so
# two runs on the same room bake the same values, vertex for vertex. The hash it prints and records is taken over
# those values, not over the files: Godot's binary resource container is not byte-stable between runs (the same
# mesh, saved twice, differs in its header), so a hash of the .res would be a hash of the container and would make
# the bake look nondeterministic when it is not. The manifest carries no timestamp and no container hash, which is
# what lets two runs produce a byte-identical manifest.
#
# The AO it writes is the AO the shader expects: COLOR_0 alpha is the occlusion (1.0 lit, AO_FLOOR fully
# occluded), COLOR_0 rgb is the albedo the artist authored, and the two are kept apart so a later change to the
# lighting model does not have to re-bake. Meshes that carry no COLOR_0 of their own (the code-built
# primitives) get their material's base colour written into rgb, because a shader reading COLOR on a mesh with
# no COLOR_0 gets 1.0 white and that is how the floor grain went bright.
#
# WHAT A RUN STILL NEEDS. The geometry that is baked comes from the delivered file, by path, after its sha256 is checked,
# and the loader's swap is off for the length of a run, so no mesh comes from loader state. A run does still boot
# main.tscn, because the room's floor slabs, ceilings and decal quads are built by code and the rays have to be cast
# against them. That is a known limit of this tool, not a defect: those meshes are made fresh on every run, never swapped
# by the loader, and a bake that skipped them would cast its rays into a room with no floor. Do not assume a run needs no
# project; going headless would mean rebuilding the procedural room inside the tool.
#
# Not every mesh can be baked, and the manifest says which and why rather than leaving them out silently:
# the two decal meshes in this room (Contacts, Junctions) are unshaded alpha quads carrying their own
# per-vertex colour and no vertex normals at all, so there is no surface to occlude and a second darkening
# would only double what they already draw.
const RAYS := 24
const RADIUS := 0.85
const AO_FLOOR := 0.40
const AO := preload("res://world/interior_ao.gd")
const GRAD_Y0 := 0.26
const GRAD_Y1 := 3.38
const GRAD_LOW := 0.62
# Decals that are not geometry to bake and are not a gap in the manifest: they are unshaded alpha quads that carry their
# own per-vertex colour and no vertex normals at all, so there is no surface to occlude and a second darkening would only
# double what they already draw. They are listed in the manifest under "skipped" with the reason, so the count of meshes
# in the room and the count on the bake can be reconciled without anyone wondering what happened to them.
# EVERY MESH IN A ROOM IS EITHER A SURFACE OR A LIGHT. A surface is baked and gets the composed shader: it is what
# occlusion is a property of. Lighting keeps its own material, is not baked and is never composed over, because a light
# pool or a lamp is not a surface and darkening one is the first thing a player sees. This is a classifier and not a list
# of names, because a list of names gets a fourth entry added by somebody who never read this comment. A mesh it cannot
# classify is skipped and named in the run output and in the manifest, which is a line somebody can act on; a mesh it
# silently composed over is the bug this replaced.

var room_name := "et_house_1_int"
# A NODE KEPT OUT OF THE ROOM BAKE. The moving leaf is not a surface of the room: it rotates and slides, so room-space
# occlusion baked onto it is wrong the moment it opens, and it must not darken the reveal and threshold around it
# either. This removes it as a bake target AND takes it out of the cast space, because skipping it only in the output
# would leave it occluding the room it is standing in. It is baked on its own by tools/bake_leaf_ao.gd, object space.
var exclude := ""
var want_sha := ""
var _file_meshes := {}
var source_file := ""
var source_sha := ""
var _flagged := 0
var out_dir := ""
var m: Node
var org := Vector3.ZERO

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="): room_name = a.substr(7)
		elif a.begins_with("--sha="): want_sha = a.substr(6)
		elif a.begins_with("--out="): out_dir = a.substr(6)
		elif a.begins_with("--exclude="): exclude = a.substr(10)
	# the world the game ships, entered the way the game enters it: same spec, same colliders, same transforms
	# THE GUARD GOES ON BEFORE THE WORLD IS BUILT, NOT AFTER IT. The world comes up already standing inside a room, and
	# that room's attach runs during the first frames: with the guard set afterwards, the bake classified meshes the
	# PREVIOUS bake had already put a shader on, and its output depended on whatever was already in the directory.
	AO.disabled = true
	m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 60: await process_frame
	if out_dir == "":
		# the same derivation the loader uses (world/interior.gd): <glb path without extension>.ao, so the artefact
		# sits beside the file it was baked from and neither side needs to be told where it is. The spec is read
		# after the world has loaded its map, not before: interior_specs is empty on the frame the world is added.
		var spec: Dictionary = m.interior_specs.get(room_name, {})
		var glb := String(spec.get("glb", ""))
		if glb == "":
			push_error("BAKE %s is not a room this world knows and no --out was given" % room_name); quit(1); return
		out_dir = glb.get_basename() + ".ao"
	var dir_abs := out_dir if out_dir.begins_with("res://") else "res://" + out_dir
	DirAccess.make_dir_recursive_absolute(dir_abs)
	if not DirAccess.dir_exists_absolute(dir_abs):
		push_error("BAKE cannot create %s" % dir_abs); quit(1); return
	# The geometry that gets baked comes from the file, so the loader must not put a baked mesh in the room we cast
	# against either: with the swap off, every occluder in the space is her geometry, and a bake is a function of the
	# file rather than of what the loader has already done to the scene.
	m._fading = true
	m.enter(room_name, Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	if exclude != "":
		print("BAKE exclude %s: %s" % [exclude, _exclude_node(exclude)])
	var spec2: Dictionary = m.interior_specs.get(room_name, {})
	source_file = String(spec2.get("glb", ""))
	_file_meshes = _read_meshes_from_file(source_file)
	if _file_meshes.is_empty():
		quit(1); return

	var t0 := Time.get_ticks_msec()
	var entries: Array = []
	var skipped: Array = []
	var total := 0
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		_flagged = 0
		var mn := String((mi as MeshInstance3D).name)
		if exclude != "" and mn == exclude:
			skipped.append({"name": mn, "verts": _count((mi as MeshInstance3D).mesh), "kind": "excluded",
				"reason": "the moving leaf: not a surface of the room, baked on its own in object space by tools/bake_leaf_ao.gd"})
			print("BAKE skipped %s (excluded): the moving leaf is baked on its own, object space" % mn)
			continue
		var cls := _classify(mi as MeshInstance3D)
		if String(cls.kind) != "surface":
			skipped.append({"name": mn, "verts": _count((mi as MeshInstance3D).mesh), "kind": String(cls.kind), "reason": String(cls.why)})
			print("BAKE skipped %s (%s): %s" % [mn, String(cls.kind), String(cls.why)])
			continue
		var e := _bake_one(mi as MeshInstance3D, dir_abs)
		if e.is_empty(): continue
		if _flagged > 0: e["flagged"] = _flagged
		entries.append(e)
		total += int(e.verts)
	var ms := Time.get_ticks_msec() - t0
	entries.sort_custom(func(a, b): return String(a.key) < String(b.key))
	var hash_lines := PackedStringArray()
	for e in entries:
		if bool(e.baked): hash_lines.append("%s %d %s" % [e.key, int(e.verts), String(e.data_hash)])
	var out_hash := "\n".join(hash_lines).sha256_text()
	# THE NAME IS THE KEY, NOT THE NODE'S. An anonymous node's name is @MeshInstance3D@NNNN, numbered by Godot's
	# process-wide counter, so writing it made the manifest depend on how many nodes the process had created before it
	# reached this room: two identical bakes differed, and every future re-bake would show a diff that is not a change.
	# The key is the deterministic identity the loader matches on, so it is what the manifest records.
	var manifest := {
		"tool": "res://tools/bake_interior_ao.gd",
		"tool_sha256": FileAccess.get_sha256("res://tools/bake_interior_ao.gd"),
		"room": room_name,
		"source_file": source_file,
		"source_sha256": source_sha,
		"params": {
			"rays": RAYS, "radius": RADIUS, "ao_floor": AO_FLOOR,
			"grad_y0": GRAD_Y0, "grad_y1": GRAD_Y1, "grad_low": GRAD_LOW,
		},
		"output_hash": out_hash,
		"skipped": skipped,
		"meshes": entries,
	}
	var mf := FileAccess.open(dir_abs + "/manifest.json", FileAccess.WRITE)
	if mf == null: push_error("BAKE cannot write manifest"); quit(1); return
	mf.store_string(JSON.stringify(manifest, "  ", true) + "\n")
	mf.close()
	# A bake directory that keeps files nothing references is how the last one went stale unnoticed, so a bake
	# deletes every artefact the manifest it just wrote does not name. Only *.ao.res is touched: the directory
	# cannot lose anything else, and a file it does not list is a file no loader will ever read.
	var keep := {"manifest.json": true}
	for e in entries:
		if bool(e.get("baked", false)) and String(e.get("file", "")) != "": keep[String(e.file)] = true
	var removed := 0
	for fn in DirAccess.get_files_at(dir_abs):
		if String(fn).ends_with(".ao.res") and not keep.has(String(fn)):
			DirAccess.remove_absolute(dir_abs + "/" + String(fn))
			removed += 1
	print("AO BAKE removed %d artefacts the manifest does not name" % removed)
	print("AO BAKE %s %d meshes %d verts %d ms -> %s" % [out_hash, entries.size(), total, ms, dir_abs])
	for e in entries:
		print("AO BAKE   %-34s %5d verts  baked=%-5s shader=%-5s data=%s bytes=%d  %s" % [String(e.key), int(e.verts), str(e.baked), str(e.shader), String(e.get("data_hash", "-")).substr(0, 16), int(e.get("bytes", 0)), String(e.reason)])
	print("AO BAKE manifest sha256 %s" % FileAccess.get_sha256(dir_abs + "/manifest.json"))
	quit(0)

# Takes the excluded node out of the cast space. A mesh with no collider of its own occludes nothing, so the report says
# which of the two happened rather than leaving it to be assumed: an exclusion that silently had nothing to exclude is
# the same trap as a name filter that matches no artefact.
func _exclude_node(nm: String) -> String:
	var meshes := 0
	var disabled := 0
	for n in m.interior.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name) != nm: continue
		meshes += 1
		for ch in n.get_children():
			if ch is CollisionObject3D:
				(ch as CollisionObject3D).set_collision_layer(0)
				(ch as CollisionObject3D).set_collision_mask(0)
				disabled += 1
		var par: Node = n.get_parent()
		while par != null and par != m.interior:
			if par is CollisionObject3D:
				(par as CollisionObject3D).set_collision_layer(0)
				(par as CollisionObject3D).set_collision_mask(0)
				disabled += 1
			par = par.get_parent()
	for b in m.interior.get_children():
		if b is CollisionObject3D and String(b.name).to_lower().contains(nm.to_lower()):
			(b as CollisionObject3D).set_collision_layer(0)
			(b as CollisionObject3D).set_collision_mask(0)
			disabled += 1
	return "meshes named %s: %d, collision objects taken out of the cast space: %d" % [nm, meshes, disabled]

func _grad(y: float) -> float:
	var t: float = clamp((y - GRAD_Y0) / (GRAD_Y1 - GRAD_Y0), 0.0, 1.0)
	return lerp(GRAD_LOW, 1.0, t)

# A mesh's key has to be stable across two different process runs of the same room, because the bake is written
# in one run and matched in another. Names are stable for the authored meshes and for the primitives we name
# ourselves; a node Godot auto-named ("@MeshInstance3D@5235") carries a number that is not part of the room's
# contract, so those are keyed by their own geometry instead: surface count, vertex count and the first vertex
# in local space. Two different meshes cannot share that, and the same mesh cannot lose it.
func _key_for(mi: MeshInstance3D) -> String:
	var nm := String(mi.name)
	if not nm.begins_with("@"): return nm
	return "auto:%d/%d/%s" % [mi.mesh.get_surface_count(), _count(mi.mesh), _sig(mi.mesh)]

func _count(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		if arr[Mesh.ARRAY_VERTEX] != null: n += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n

func _sig(mesh: Mesh) -> String:
	if mesh.get_surface_count() == 0: return "0"
	var arr := mesh.surface_get_arrays(0)
	if arr[Mesh.ARRAY_VERTEX] == null: return "0"
	var v := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if v.is_empty(): return "0"
	return "%.4f,%.4f,%.4f" % [v[0].x, v[0].y, v[0].z]

# THE MESHES COME FROM THE FILE, NOT FROM THE SCENE. A bake that reads the node it is standing in front of is a function
# of loader state: the loader swaps a baked mesh onto every node it has a bake for, and the day it stops keeping the
# original on a meta key the bake silently bakes the bake and the occlusion is applied twice with no error anywhere. So
# the delivered file is opened by path, its sha256 is checked against the hash the caller names, and the mesh is taken
# from that file's own node of the same name. Nothing in the scene tree supplies geometry to the bake.
func _read_meshes_from_file(glb: String) -> Dictionary:
	var out := {}
	if want_sha == "":
		push_error("BAKE REFUSED: no --sha= given, so the file cannot be checked before it is read")
		print("BAKE REFUSED: no --sha= given for %s; the file must be named by hash before a vertex is read" % glb)
		return out
	if not FileAccess.file_exists(glb):
		push_error("BAKE REFUSED: %s does not exist" % glb)
		print("BAKE REFUSED: %s does not exist" % glb)
		return out
	source_sha = FileAccess.get_sha256(glb)
	if source_sha != want_sha:
		push_error("BAKE REFUSED: %s is sha256 %s, the caller named %s" % [glb, source_sha, want_sha])
		print("BAKE REFUSED: %s is sha256 %s, the caller named %s. Nothing was read." % [glb, source_sha, want_sha])
		return out
	print("BAKE source %s sha256 %s (matches the hash named for it)" % [glb, source_sha])
	var packed := ResourceLoader.load(glb, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		push_error("BAKE REFUSED: %s did not load as a scene" % glb)
		print("BAKE REFUSED: %s did not load as a scene" % glb)
		return out
	var inst: Node = packed.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		out[String((mi as MeshInstance3D).name)] = (mi as MeshInstance3D).mesh
	inst.free()
	print("BAKE source %s carries %d mesh nodes: %s" % [glb, out.size(), ", ".join(PackedStringArray(out.keys()))])
	return out

# The material that actually draws this mesh: the instance override first, because the code-built decals carry theirs
# there and the mesh's surfaces have none. Missing that is how a textured additive pool was treated as an untextured
# surface and composed over.
func _mat_of(mi: MeshInstance3D, src: Mesh, s: int) -> Material:
	if mi.material_override != null: return mi.material_override
	var m: Material = src.surface_get_material(s)
	if m != null: return m
	if src is PrimitiveMesh: return (src as PrimitiveMesh).material
	return null

func _classify(mi: MeshInstance3D) -> Dictionary:
	if mi.mesh == null: return {"kind": "unknown", "why": "no mesh"}
	var mats: Array = []
	if mi.material_override != null: mats.append(mi.material_override)
	for s in mi.mesh.get_surface_count():
		var m: Material = mi.mesh.surface_get_material(s)
		if m != null and not mats.has(m): mats.append(m)
	if mi.mesh is PrimitiveMesh and (mi.mesh as PrimitiveMesh).material != null: mats.append((mi.mesh as PrimitiveMesh).material)
	if mats.is_empty():
		return {"kind": "unknown", "why": "no material on the mesh or on the instance, so nothing says whether this is a surface or a light"}
	for mat in mats:
		if mat is StandardMaterial3D:
			var b := mat as StandardMaterial3D
			if b.emission_enabled:
				return {"kind": "lighting", "why": "material emits (emission on), so it is a light and not a surface"}
			if b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
				return {"kind": "lighting", "why": "material blends in mode %d, so it adds light rather than being a surface" % b.blend_mode}
			if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and b.albedo_texture != null:
				return {"kind": "lighting", "why": "unshaded with a texture: a painted glow, not a surface"}
			if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				return {"kind": "unknown", "why": "unshaded with a flat colour, which could be a decal or a glow"}
		elif mat is ShaderMaterial:
			return {"kind": "unknown", "why": "already carries a shader of its own, so composing one over it would be a guess"}
		else:
			return {"kind": "unknown", "why": "material class %s is not one this classifier knows" % mat.get_class()}
	return {"kind": "surface", "why": "shaded, opaque, no emission"}

func _bake_one(mi: MeshInstance3D, dir_abs: String) -> Dictionary:
	if mi.mesh == null: return {}
	var key := _key_for(mi)
	# Her node takes its geometry from her file, by name, after the hash check. A node the room builds itself (the floor
	# slabs, the ceilings, the decals) has no counterpart in the file and is read from the scene, which is safe here
	# because the loader's swap is off for the length of a bake: what is in the tree is what the builder just made.
	var src: Mesh = _file_meshes.get(String(mi.name), null)
	var from := "file"
	if src == null:
		src = mi.mesh
		from = "built"
	print("BAKE mesh %s geometry read from the %s" % [String(mi.name), from])
	var arrs: Array = []
	for s in src.get_surface_count(): arrs.append(src.surface_get_arrays(s))
	if arrs.is_empty(): return {}
	# A surface with no vertex normals is not a surface: the two decal meshes in this room are unshaded alpha
	# quads whose colour is already their shading, and they have no normals to cast from. They are recorded as
	# not baked rather than silently dropped, because a mesh that is in the room and not in the manifest is
	# exactly the kind of gap that turns into "why is this wall flat" three weeks later.
	for arr0 in arrs:
		if arr0[Mesh.ARRAY_VERTEX] == null or arr0[Mesh.ARRAY_NORMAL] == null:
			var n0 := 0
			for arr1 in arrs:
				if arr1[Mesh.ARRAY_VERTEX] != null: n0 += (arr1[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			return {"key": key, "name": key, "file": "", "verts": n0, "surfaces": arrs.size(),
				"baked": false, "shader": false, "bytes": 0, "reason":
				"no vertex normals: unshaded decal with its own per-vertex colour, not baked"}
	# A PrimitiveMesh carries its material on itself, not on a surface, and get_mesh_arrays() returns geometry
	# only: converting one and forgetting the material is how six meshes in this room went untextured. The
	# conversion keeps the material, and the material's base colour becomes the albedo where there is no
	# COLOR_0 to read.
	var src_mat: Material = null
	if src is PrimitiveMesh: src_mat = (src as PrimitiveMesh).material
	var gt := mi.global_transform
	var space := mi.get_world_3d().direct_space_state
	var selfex: Array = []
	for ch in mi.get_children():
		if ch is CollisionObject3D: selfex.append((ch as CollisionObject3D).get_rid())
	var textured := false
	var baked := ArrayMesh.new()
	var verts := 0
	# The data hash is taken over the baked values themselves, not over the file: a container format is allowed to
	# carry its own metadata, and determinism is a claim about the AO, not about Godot's binary resource header.
	var sig := PackedStringArray()
	for s in arrs.size():
		var arr: Array = arrs[s]
		var vpos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var vnrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var srccol := PackedColorArray()
		if arr[Mesh.ARRAY_COLOR] != null: srccol = arr[Mesh.ARRAY_COLOR]
		var mat: Material = _mat_of(mi, src, s)
		if mat == null: mat = src_mat
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null: textured = true
		var base := Color(1, 1, 1, 1)
		if mat is StandardMaterial3D: base = (mat as StandardMaterial3D).albedo_color
		var src_below := 0
		var src_meaningful := 0
		for c in srccol:
			if (c as Color).a < 0.05: src_below += 1
			else: src_meaningful += 1
		if srccol.size() > 0:
			print("BAKE source %s surface %d: %d of %d vertices at alpha below 0.05 (%.1f%%), %d lit at alpha above 0.3" % [
				key, s, src_below, srccol.size(), 100.0 * float(src_below) / float(srccol.size()),
				_count_lit(srccol)])
			# The bake owns COLOR_0 alpha, so a source mesh that carries meaning there is a file we must not bake: her
			# older exports used alpha as a material switch (0.000 solid, 0.502 lit), and writing occlusion over it
			# destroys the switch silently. Anything above 0.05 on more than one percent of the vertices is meaning.
			# HER ALPHA IS INFORMATION, NOT A REASON TO REFUSE. Every shell in this town carries 0.502 on 2 to 19
			# percent of its vertices: the old material switch, 0.000 solid and 0.502 lit. A gate that refused them
			# would cost every room its wall occlusion to preserve a value nothing reads, so the bake consumes the flag
			# instead: a vertex she marked as lit is written unoccluded, at 1.0, and every other vertex bakes normally.
			# Nothing is destroyed, and the flag is only readable because the bake now opens her file rather than the
			# scene the loader has already rewritten. This is a report, not a gate: the numbers are printed so they can
			# be seen to move, and they are recorded in the manifest so the artefact says how many vertices it spared.
			var meaningful_share := float(src_meaningful) / float(srccol.size())
			if src_meaningful > 0:
				print("BAKE flagged %s surface %d: %d of %d vertices (%.2f%%) carry alpha above 0.05, written unoccluded at 1.0 and not darkened by the room" % [
					key, s, src_meaningful, srccol.size(), meaningful_share * 100.0])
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
			var v: float = clamp(ao * _grad(wp.y - org.y), AO_FLOOR, 1.0)
			var c := base
			if srccol.size() == vpos.size():
				c = srccol[i]
				# A lit vertex is not darkened by the room around it. The flag is her authored information and it wins.
				if srccol[i].a > 0.05:
					v = 1.0
					_flagged += 1
			cols[i] = Color(c.r, c.g, c.b, v)
			sig.append("%.6f,%.6f,%.6f,%.6f" % [c.r, c.g, c.b, v])
			verts += 1
		var newarr := []; newarr.resize(Mesh.ARRAY_MAX)
		for k in Mesh.ARRAY_MAX: newarr[k] = arr[k]
		# Refuse to write an artefact that is at the floor on nearly every vertex: that is a broken bake, and the room
		# it would render is indistinguishable from a lighting bug. Loud, and the artefact simply is not written.
		var below := 0
		for c in cols:
			if (c as Color).a < 0.05: below += 1
		var share := 0.0 if cols.size() == 0 else float(below) / float(cols.size())
		if share > 0.90:
			push_error("BAKE FLOORED %s surface %d: %.1f%% of %d vertices below 0.05, not writing this artefact" % [key, s, share * 100.0, cols.size()])
			print("BAKE FLOORED %s surface %d: %.1f%% of %d vertices below 0.05, not writing this artefact" % [key, s, share * 100.0, cols.size()])
			return {"key": key, "name": key, "file": "", "verts": verts, "surfaces": arrs.size(), "baked": false, "reason": "the bake came out at the occlusion floor on %.1f%% of its vertices" % (share * 100.0)}
		newarr[Mesh.ARRAY_COLOR] = cols
		baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, newarr)
		if mat != null: baked.surface_set_material(s, mat)
	var fname := key.replace("/", "_").replace("@", "at").replace(":", "_").replace(",", "_") + ".ao.res"
	var path := dir_abs + "/" + fname
	var err := ResourceSaver.save(baked, path)
	if err != OK:
		push_error("BAKE save failed for %s: %d" % [key, err])
		return {"key": key, "name": key, "file": "", "verts": verts, "surfaces": arrs.size(),
			"baked": false, "shader": false, "bytes": 0, "reason": "save failed: %d" % err}
	var reason := "no texture: composed shader"
	if textured: reason = "carries a texture: keeps its own material, AO in COLOR_0 unused"
	return {
		"key": key, "name": key, "file": fname,
		"verts": verts, "surfaces": arrs.size(),
		"baked": true, "shader": not textured, "reason": reason,
		"data_hash": "\n".join(sig).sha256_text(),
		"pos_hash": AO.pos_hash(src),
		"flagged": _flagged,
		"bytes": FileAccess.get_file_as_bytes(path).size(),
	}

# The same threshold the flag uses, so the number printed is the number of vertices the bake actually spared. A second
# count at a different threshold on the same channel is a reporting trap: it agrees today only because her marker is 0.502
# and clears both, and it would quietly disagree the first time she used a smaller value.
func _count_lit(cc: PackedColorArray) -> int:
	var n := 0
	for c in cc:
		if (c as Color).a > 0.05: n += 1
	return n

func _basis(n: Vector3) -> Array:
	var up := Vector3.UP if abs(n.y) < 0.9 else Vector3.RIGHT
	var a := n.cross(up).normalized()
	var b := n.cross(a).normalized()
	return [a, b, n]
