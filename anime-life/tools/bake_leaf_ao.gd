extends SceneTree
# Build-time OBJECT-SPACE, SELF-OCCLUSION-ONLY AO bake for one moving leaf.
#
# This is the second half of the leaf/room AO split. The room bake (tools/bake_interior_ao.gd) excludes the leaf
# entirely - it is neither an occluder in that bake nor a receiver of it - and the leaf gets its own artefact here.
# Object space, not world: the leaf rotates and slides, so an occlusion value baked in world space would be wrong the
# moment it moves. Everything below is computed in the leaf's own vertex coordinates, which travel with it.
#
# SELF-OCCLUSION ONLY. The rays are cast against the leaf's own triangles and nothing else. That is deliberate and it
# has a known consequence the review has to judge: the leaf will not carry the darkening the frame and the reveal cast
# on it in the closed pose, because those surfaces are not in this bake. A leaf-local contact-darkening band is the
# documented option if the closed edge reads flat; it is not done here.
#
# The geometry comes from the delivered file by path after its sha256 is checked, exactly as the room bake does it.
# No world is booted: this bake needs no scene, no collider and no renderer, and it runs headless.
#
#   Godot_v4.3-stable_linux.x86_64 --headless --path anime-life -s tools/bake_leaf_ao.gd -- \
#       --glb=res://assets/models/easttown/interiors/et_house_4_int.glb \
#       --sha=<sha256 of that file> --node=leaf_front --out=res://assets/models/easttown/interiors/et_house_4_int.ao
#
# The artefact is written beside the room's own, under its own name, and the manifest is keyed to the leaf's own input
# hash: the room artefact and the leaf artefact each name the file they were made from, so neither can be mistaken for
# the other's.
const AO := preload("res://world/interior_ao.gd")
const RAYS := 24
const RADIUS := 0.85
const AO_FLOOR := 0.40

var glb := ""
var node_name := "leaf_front"
var want_sha := ""
var out_dir := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--glb="): glb = a.substr(6)
		elif a.begins_with("--node="): node_name = a.substr(7)
		elif a.begins_with("--sha="): want_sha = a.substr(6)
		elif a.begins_with("--out="): out_dir = a.substr(6)
	if glb == "" or want_sha == "":
		push_error("LEAFBAKE REFUSED: --glb= and --sha= are both required")
		quit(1); return
	if not FileAccess.file_exists(glb):
		push_error("LEAFBAKE REFUSED: %s does not exist" % glb)
		quit(1); return
	var sha := FileAccess.get_sha256(glb)
	if sha != want_sha:
		push_error("LEAFBAKE REFUSED: %s is sha256 %s, the caller named %s. Nothing was read." % [glb, sha, want_sha])
		quit(1); return
	print("LEAFBAKE source %s sha256 %s (matches the hash named for it)" % [glb, sha])
	var packed := ResourceLoader.load(glb, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		push_error("LEAFBAKE REFUSED: %s did not load as a scene" % glb)
		quit(1); return
	var inst: Node = packed.instantiate()
	var mi: MeshInstance3D = null
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name) == node_name:
			mi = n as MeshInstance3D
			break
	if mi == null or mi.mesh == null:
		push_error("LEAFBAKE REFUSED: %s carries no mesh node named %s" % [glb, node_name])
		var have := PackedStringArray()
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			have.append(String((n as MeshInstance3D).name))
		print("LEAFBAKE the file carries: %s" % ", ".join(have))
		inst.free(); quit(1); return
	var src: Mesh = mi.mesh
	inst.free()
	if out_dir == "": out_dir = glb.get_basename() + ".ao"
	var dir_abs := out_dir if out_dir.begins_with("res://") else "res://" + out_dir
	DirAccess.make_dir_recursive_absolute(dir_abs)

	# THE LEAF'S OWN TRIANGLES, in its own space. Every surface of the node is treated as one body: a leaf authored as
	# two surfaces (a face and its back) still occludes itself, and splitting the bake per surface would make each face
	# blind to the other.
	var tris := PackedVector3Array()
	var vpos_all := PackedVector3Array()
	var vnrm_all := PackedVector3Array()
	var col_all := PackedColorArray()
	var surf_cols: Array = []
	var base := Color(1, 1, 1, 1)
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var vn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		if vp == null or vn == null:
			push_error("LEAFBAKE REFUSED: %s surface %d has no vertex normals, so there is no hemisphere to cast into" % [node_name, s])
			quit(1); return
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var off := vpos_all.size()
		if idx.is_empty():
			for i in range(0, vp.size() - 2, 3):
				tris.append(vp[i]); tris.append(vp[i + 1]); tris.append(vp[i + 2])
		else:
			for i in range(0, idx.size() - 2, 3):
				tris.append(vp[idx[i]]); tris.append(vp[idx[i + 1]]); tris.append(vp[idx[i + 2]])
		for i in vp.size():
			vpos_all.append(vp[i]); vnrm_all.append(vn[i])
		var sc := PackedColorArray()
		if arr[Mesh.ARRAY_COLOR] != null: sc = arr[Mesh.ARRAY_COLOR]
		surf_cols.append({"off": off, "n": vp.size(), "cols": sc})
		var mat: Material = src.surface_get_material(s)
		if mat is StandardMaterial3D: base = (mat as StandardMaterial3D).albedo_color
	print("LEAFBAKE %s: %d vertices, %d triangles, %d surfaces, object space" % [node_name, vpos_all.size(), tris.size() / 3, src.get_surface_count()])

	var cols := PackedColorArray(); cols.resize(vpos_all.size())
	var sig := PackedStringArray()
	var t0 := Time.get_ticks_msec()
	for i in vpos_all.size():
		var wp := vpos_all[i]
		var wn := vnrm_all[i].normalized()
		var hits := 0
		var basis := _basis(wn)
		for r in RAYS:
			var ang := TAU * float(r) / float(RAYS)
			var tilt := 0.9 * float((r % 5) + 1) / 5.0
			var d: Vector3 = (wn + (basis[0] * cos(ang) + basis[1] * sin(ang)) * tilt).normalized()
			if _hit(wp + wn * 0.012, d, tris, wp): hits += 1
		var ao: float = clamp(1.0 - float(hits) / float(RAYS) * 1.15, AO_FLOOR, 1.0)
		var c := base
		for sc2 in surf_cols:
			if i >= int(sc2.off) and i < int(sc2.off) + int(sc2.n) and (sc2.cols as PackedColorArray).size() == int(sc2.n):
				c = (sc2.cols as PackedColorArray)[i - int(sc2.off)]
		cols[i] = Color(c.r, c.g, c.b, ao)
		sig.append("%.6f,%.6f,%.6f,%.6f" % [c.r, c.g, c.b, ao])
	var mn := 1.0; var mx := 0.0; var sum := 0.0
	for c in cols:
		var a := (c as Color).a
		mn = minf(mn, a); mx = maxf(mx, a); sum += a
	var mean := 0.0 if cols.size() == 0 else sum / float(cols.size())
	print("LEAFBAKE stats: occlusion min %.4f mean %.4f max %.4f over %d vertices" % [mn, mean, mx, cols.size()])
	var ms := Time.get_ticks_msec() - t0
	var out_hash := "\n".join(sig).sha256_text()

	var baked := ArrayMesh.new()
	var s0 := 0
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var newarr := []; newarr.resize(Mesh.ARRAY_MAX)
		for k in Mesh.ARRAY_MAX: newarr[k] = arr[k]
		newarr[Mesh.ARRAY_COLOR] = cols.slice(s0, s0 + vp.size())
		baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, newarr)
		var mat: Material = src.surface_get_material(s)
		if mat != null: baked.surface_set_material(s, mat)
		s0 += vp.size()
	var fname := node_name + ".ao.res"
	var path := dir_abs + "/" + fname
	var err := ResourceSaver.save(baked, path)
	if err != OK:
		push_error("LEAFBAKE save failed: %d" % err)
		quit(1); return
	var manifest := {
		"tool": "res://tools/bake_leaf_ao.gd",
		"tool_sha256": FileAccess.get_sha256("res://tools/bake_leaf_ao.gd"),
		"kind": "leaf_object_space_self_occlusion",
		"node": node_name,
		"source_file": glb,
		"source_sha256": sha,
		"params": {"rays": RAYS, "radius": RADIUS, "ao_floor": AO_FLOOR, "space": "object"},
		"output_hash": out_hash,
		"file": fname,
		"verts": vpos_all.size(),
		"tris": tris.size() / 3,
		"ms": ms,
		"ao_min": mn, "ao_mean": mean, "ao_max": mx,
		"pos_hash": AO.pos_hash(src),
		"note": "self-occlusion only: the frame and reveal are not in this bake, by design",
	}
	var mf := FileAccess.open(dir_abs + "/manifest_leaf.json", FileAccess.WRITE)
	if mf == null: push_error("LEAFBAKE cannot write manifest"); quit(1); return
	mf.store_string(JSON.stringify(manifest, "  ", true) + "\n")
	mf.close()
	print("LEAFBAKE %s %d verts %d tris %d ms -> %s" % [out_hash, vpos_all.size(), tris.size() / 3, ms, dir_abs + "/" + fname])
	print("LEAFBAKE manifest sha256 %s" % FileAccess.get_sha256(dir_abs + "/manifest_leaf.json"))
	quit(0)

# Moller-Trumbore, against the leaf's own triangles only, skipping any triangle that uses the vertex being shaded.
# A ray that starts inside the leaf's own surface is not an occlusion; the 0.02 m floor and the 0.012 m lift do that.
func _hit(o: Vector3, d: Vector3, tris: PackedVector3Array, v: Vector3) -> bool:
	for t in range(0, tris.size(), 3):
		var a := tris[t]; var b := tris[t + 1]; var c := tris[t + 2]
		if a.distance_to(v) < 1e-4 or b.distance_to(v) < 1e-4 or c.distance_to(v) < 1e-4: continue
		var e1 := b - a; var e2 := c - a
		var p := d.cross(e2)
		var det := e1.dot(p)
		if absf(det) < 1e-9: continue
		var inv := 1.0 / det
		var tv := o - a
		var u := tv.dot(p) * inv
		if u < 0.0 or u > 1.0: continue
		var q := tv.cross(e1)
		var vv := d.dot(q) * inv
		if vv < 0.0 or u + vv > 1.0: continue
		var tt := e2.dot(q) * inv
		if tt > 0.02 and tt < RADIUS: return true
	return false

func _basis(n: Vector3) -> Array:
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var a := n.cross(up).normalized()
	var b := n.cross(a).normalized()
	return [a, b, n]
