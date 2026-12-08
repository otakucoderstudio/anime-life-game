extends SceneTree
# Cut rectangular openings into an east-town house shell, into a DERIVED copy beside her file.
#
# Her delivered GLB is never modified. The output is a separate artefact (et_house_4_green_bungalow_cut.glb) that
# the room spec can point at, so a re-delivery from her never fights our cut and the diff is one line of spec.
#
# The cut is a rectangle subtraction on every axis-aligned face inside a wall's thickness band: the wall's own
# front and back faces get the hole, and so does any face of a window surround box that closes the opening, which
# is what turns a surround box into a ring. Glazing is left alone: her kits carry vertex colour with COLOR.a 0.5
# on lit windows and signs (docs/hotaru/easttown/INTEGRATION.md), so a face with a bright alpha is skipped.
#
#   timeout 110 xvfb-run -a -s "-screen 0 1280x720x24" Godot_v4.3-stable_linux.x86_64 --path anime-life \
#     --rendering-driver opengl3 --resolution 1280x720 -s tools/cut_shell_windows.gd -- --house=et_house_4_green_bungalow
const H4_WINDOWS := [
	{"axis": "z", "band": [-2.5600, -2.2500], "u": [-2.7479, -1.4945], "v": [1.3000, 2.5000], "name": "front"},
	# the door: the shell's opening is a trapezoid, 1016 mm at y 0.27 narrowing to 980 mm at y 2.19, bottom edge
	# y 0.2400 and head 2.2000. The current opening is entirely inside this rectangle, so subtracting the rectangle
	# makes the jambs vertical at +-0.5100 and removes only the slivers: 2 mm per jamb at the sill, 20 mm at the head.
	{"axis": "z", "band": [-2.5600, -2.2500], "u": [-0.5100, 0.5100], "v": [0.2400, 2.2000], "name": "door"},
	{"axis": "x", "band": [2.9000, 3.1800], "u": [1.1114, 2.2864], "v": [1.3000, 2.5000], "name": "east a"},
	{"axis": "x", "band": [2.9000, 3.1800], "u": [-1.2387, -0.0636], "v": [1.3000, 2.5000], "name": "east b"},
	{"axis": "x", "band": [-3.1800, -2.9000], "u": [1.1114, 2.2864], "v": [1.3000, 2.5000], "name": "west a"},
	{"axis": "x", "band": [-3.1800, -2.9000], "u": [-1.2387, -0.0636], "v": [1.3000, 2.5000], "name": "west b"},
]
const GLASS_ALPHA := 0.3

var house := "et_house_4_green_bungalow"
var cuts: Array = []
var cut_log: Array = []
var diag_prints: int = 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--house="): house = a.substr(8)
	for a in OS.get_cmdline_user_args():
		if a == "--selftest": _selftest(); return
	cuts = H4_WINDOWS if house.begins_with("et_house_4") else []
	if cuts.is_empty(): print("CUT no cut list for %s, nothing to do" % house); quit(1); return
	var src := "res://assets/models/easttown/%s.glb" % house
	var dst := "res://assets/models/easttown/%s_cut.glb" % house
	var inst: Node3D = (load(src) as PackedScene).instantiate()
	root.add_child(inst)
	for i in 4: await process_frame
	var kept := 0
	var split_in := 0
	var split_out := 0
	var added := 0
	var skipped_glass := 0
	var area_before := 0.0
	var area_after := 0.0
	var expected := 0.0
	var layers := {}
	var out_root := Node3D.new(); out_root.name = house + "_cut"
	var meshes: Array = []
	if inst is MeshInstance3D: meshes.append(inst)
	meshes.append_array(inst.find_children("*", "MeshInstance3D", true, false))
	print("CUT %s: %d mesh nodes in the source" % [house, meshes.size()])
	for mi in meshes:
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		for s in m3.mesh.get_surface_count():
			var arr := m3.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var cc = arr[Mesh.ARRAY_COLOR]
			var idx = arr[Mesh.ARRAY_INDEX]
			var order: PackedInt32Array = PackedInt32Array()
			if idx != null: order = idx
			else:
				order.resize(v.size()); for i in v.size(): order[i] = i
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var cols := PackedColorArray()
			var out_idx := PackedInt32Array()
			for t in range(0, order.size() - 2, 3):
				var a := v[order[t]]; var b := v[order[t + 1]]; var c := v[order[t + 2]]
				area_before += 0.5 * (b - a).cross(c - a).length()
				var na := nn[order[t]] if nn.size() > order[t] else Vector3.UP
				var ca := Color(1, 1, 1, 1)
				if cc != null and (cc as PackedColorArray).size() > order[t]: ca = (cc as PackedColorArray)[order[t]]
				# every cut that applies to this triangle, not just the first one: two window rectangles on the
				# same wall are frequently covered by one triangle, and stopping at the first match leaves the
				# second opening filled by the piece that was never subtracted
				var applicable: Array = []
				for cut in cuts:
					if _in_band(a, b, c, cut) and _covers(a, b, c, cut): applicable.append(cut)
				for cut in applicable:
					expected += _inside_area(a, b, c, cut)
					var key := "%s depth %.4f" % [String(cut.name), a.z if String(cut.axis) == "z" else a.x]
					layers[key] = int(layers.get(key, 0)) + 1
				if applicable.is_empty():
					area_after += 0.5 * (b - a).cross(c - a).length()
					_add(verts, norms, cols, out_idx, a, b, c, na, ca)
					kept += 1
					continue
				if ca.a > GLASS_ALPHA:
					area_after += 0.5 * (b - a).cross(c - a).length()
					skipped_glass += 1
					_add(verts, norms, cols, out_idx, a, b, c, na, ca)
					continue
				var work: Array = [[a, b, c]]
				for cut in applicable:
					var nxt: Array = []
					for t3 in work:
						var ta: Vector3 = t3[0]; var tb: Vector3 = t3[1]; var tc: Vector3 = t3[2]
						if not (_in_band(ta, tb, tc, cut) and _covers(ta, tb, tc, cut)):
							nxt.append(t3); continue
						var wdep: float = ta.z if String(cut.axis) == "z" else ta.x
						if cut_log.size() < 200:
							cut_log.append("%s depth %.4f alpha %.2f" % [String(cut.name), wdep, ca.a])
						nxt.append_array(_cut_tris(ta, tb, tc, cut))
					work = nxt
				split_in += 1
				for t3 in work:
					split_out += 1
					area_after += 0.5 * ((t3[1] - t3[0]).cross(t3[2] - t3[0])).length()
					_add(verts, norms, cols, out_idx, t3[0], t3[1], t3[2], na, ca)
					added += 1
			if verts.is_empty(): continue
			# WELD. Every triangle was carrying its own three records, so an 886-triangle shell shipped 2658 of them and
			# anything that counts records saw a mesh three times the size of the geometry in it. Records merge only when
			# position, normal and colour all match to the exported precision, so a hard edge keeps its own normal and
			# nothing is averaged: no vertex moves and no face changes shape.
			var weld_before := verts.size()
			var wv := PackedVector3Array(); var wn := PackedVector3Array(); var wc := PackedColorArray()
			var wmap := {}
			var widx := PackedInt32Array(); widx.resize(out_idx.size())
			for k in out_idx.size():
				var i := out_idx[k]
				var wp := verts[i]; var wnn := norms[i]; var wcc := cols[i]
				var key := "%d,%d,%d|%d,%d,%d|%d,%d,%d" % [
					roundi(wp.x * 100000.0), roundi(wp.y * 100000.0), roundi(wp.z * 100000.0),
					roundi(wnn.x * 1000.0), roundi(wnn.y * 1000.0), roundi(wnn.z * 1000.0),
					roundi(wcc.r * 1000.0), roundi(wcc.g * 1000.0), roundi(wcc.b * 1000.0)]
				var at: int = wmap.get(key, -1)
				if at < 0:
					at = wv.size(); wmap[key] = at
					wv.append(wp); wn.append(wnn); wc.append(wcc)
				widx[k] = at
			verts = wv; norms = wn; cols = wc; out_idx = widx
			print("CUT weld surface %d: %d records before, %d after, %d triangles" % [s, weld_before, verts.size(), out_idx.size() / 3])
			var newarr := []; newarr.resize(Mesh.ARRAY_MAX)
			newarr[Mesh.ARRAY_VERTEX] = verts
			newarr[Mesh.ARRAY_NORMAL] = norms
			newarr[Mesh.ARRAY_COLOR] = cols
			newarr[Mesh.ARRAY_INDEX] = out_idx
			var am := ArrayMesh.new()
			var before := am.get_surface_count()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, newarr)
			if am.get_surface_count() == before:
				print("CUT add_surface_from_arrays produced no surface for surface %d of %s" % [s, m3.name])
			if m3.mesh.surface_get_material(s) != null: am.surface_set_material(s, m3.mesh.surface_get_material(s))
			var out := MeshInstance3D.new(); out.name = String(m3.name); out.mesh = am
			out.transform = m3.transform
			out_root.add_child(out)
	for l in cut_log: print("CUT face %s" % l)
	print("CUT %s: %d triangles kept, %d cut, %d pieces out (%d added), %d glass faces left alone" % [house, kept, split_in, split_out, added, skipped_glass])
	# the verification is the same raster the measurement used: after the cut, nothing of the wall may remain in a
	# window rectangle, and the wall outside it must still be there
	for cut in cuts:
		var hist := {}
		var inside := _samples_inside(out_root, cut, hist)
		print("CUT %s %s: %d of 81 samples still wall inside the opening, %d of 81 wall outside it" % [
			house, String(cut.name), inside, _samples_outside(out_root, cut)])
		if inside > 0:
			var ks := hist.keys(); ks.sort()
			for k in ks: print("CUT   covered by %s : %d samples" % [k, hist[k]])
	var total := 0
	for mi in out_root.find_children("*", "MeshInstance3D", true, false):
		var mm := (mi as MeshInstance3D).mesh
		if mm == null: continue
		for s in mm.get_surface_count():
			var a := mm.surface_get_arrays(s)
			var ii = a[Mesh.ARRAY_INDEX]
			total += (ii as PackedInt32Array).size() / 3 if ii != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var lk := layers.keys(); lk.sort()
	for k in lk: print("CUT layer %s : %d faces cut" % [k, layers[k]])
	print("CUT %s: area before %.4f, after %.4f, removed %.4f, sum of the %d openings %.4f, balance %s" % [
		house, area_before, area_after, area_before - area_after, cuts.size(), expected,
		"the openings and nothing else" if absf((area_before - area_after) - expected) < 0.005 else "MISMATCH %.4f" % ((area_before - area_after) - expected)])
	print("CUT %s: %d triangles in the cut mesh (source had %d)" % [house, total, _src_tris(inst)])
	if total == 0:
		print("CUT refusing to write: the cut mesh has no triangles, so every coverage number above is meaningless")
		quit(1); return
	var st := GLTFState.new()
	var doc := GLTFDocument.new()
	var err := doc.append_from_scene(out_root, st)
	if err != OK: print("CUT append_from_scene failed %d" % err); quit(1); return
	err = doc.write_to_filesystem(st, ProjectSettings.globalize_path(dst))
	if err != OK: print("CUT write failed %d" % err); quit(1); return
	print("CUT wrote %s sha256 %s" % [dst, FileAccess.get_sha256(dst)])
	quit()

func _src_tris(inst: Node3D) -> int:
	var n := 0
	var meshes: Array = []
	if inst is MeshInstance3D: meshes.append(inst)
	meshes.append_array(inst.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		var mm := (mi as MeshInstance3D).mesh
		if mm == null: continue
		for s in mm.get_surface_count():
			var a := mm.surface_get_arrays(s)
			var vv := a[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var ii = a[Mesh.ARRAY_INDEX]
			n += (ii as PackedInt32Array).size() / 3 if ii != null else vv.size() / 3
	return n

# A subtraction that removes the wrong region still produces triangles, so the tool tests itself on a case whose
# area is known before it touches a house: a 4 x 4 square minus a 1 x 1 hole in its middle is 15 square metres,
# and the hole itself must be empty.
func _selftest() -> void:
	var cut := {"axis": "z", "band": [-0.1, 0.1], "u": [1.5, 2.5], "v": [1.5, 2.5], "name": "selftest"}
	var quad := [[Vector3(0, 0, 0), Vector3(4, 0, 0), Vector3(4, 4, 0)], [Vector3(0, 0, 0), Vector3(4, 4, 0), Vector3(0, 4, 0)]]
	var area := 0.0
	var pieces: Array = []
	for t in quad:
		var covered: bool = _covers(t[0], t[1], t[2], cut)
		print("SELFTEST triangle %s covers=%s" % [t, covered])
		if not covered:
			pieces.append(t); continue
		for p in _subtract_rect(t[0], t[1], t[2], cut): pieces.append(p)
	for p in pieces: area += _area(p)
	print("SELFTEST pieces %d, area %.4f (want 15.0000), hole centre covered=%s, a corner covered=%s" % [
		pieces.size(), area, _covered_by_pieces(pieces, Vector2(2.0, 2.0)), _covered_by_pieces(pieces, Vector2(0.2, 0.2))])
	quit()

func _area(p: Array) -> float:
	var a := 0.0
	for i in range(1, p.size() - 1):
		var v0: Vector2 = Vector2(p[0].x, p[0].y)
		var v1: Vector2 = Vector2(p[i].x, p[i].y)
		var v2: Vector2 = Vector2(p[i + 1].x, p[i + 1].y)
		a += absf((v1 - v0).cross(v2 - v0)) * 0.5
	return a

func _covered_by_pieces(pieces: Array, q: Vector2) -> bool:
	for p in pieces:
		for i in range(1, p.size() - 1):
			var a := Vector2(p[0].x, p[0].y); var b := Vector2(p[i].x, p[i].y); var c := Vector2(p[i + 1].x, p[i + 1].y)
			var d: float = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
			if absf(d) < 1e-12: continue
			var l1: float = ((b.y - c.y) * (q.x - c.x) + (c.x - b.x) * (q.y - c.y)) / d
			var l2: float = ((c.y - a.y) * (q.x - c.x) + (a.x - c.x) * (q.y - c.y)) / d
			if l1 >= -0.0001 and l2 >= -0.0001 and 1.0 - l1 - l2 >= -0.0001: return true
	return false

func _in_band(a: Vector3, b: Vector3, c: Vector3, cut: Dictionary) -> bool:
	var lo: float = float(cut.band[0]); var hi: float = float(cut.band[1])
	for p in [a, b, c]:
		var w: float = p.z if String(cut.axis) == "z" else p.x
		if w < lo - 0.001 or w > hi + 0.001: return false
	return true

func _covers(a: Vector3, b: Vector3, c: Vector3, cut: Dictionary) -> bool:
	var r := _uv_rect(a, b, c, cut)
	if r.z < r.x: return false
	return r.x < float(cut.u[1]) and r.z > float(cut.u[0]) and r.y < float(cut.v[1]) and r.w > float(cut.v[0])

# The triangle's bounding rectangle in the wall's own (u, v), and nothing unless the face is axis-aligned in that
# plane: a sloped face is not something a rectangular window cut applies to.
func _uv_rect(a: Vector3, b: Vector3, c: Vector3, cut: Dictionary) -> Vector4:
	var pts := [_uv(a, cut), _uv(b, cut), _uv(c, cut)]
	var w0: float = a.z if String(cut.axis) == "z" else a.x
	for p in [a, b, c]:
		var w: float = p.z if String(cut.axis) == "z" else p.x
		if absf(w - w0) > 0.001: return Vector4(1.0, 0.0, -1.0, 0.0)
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	return Vector4(lo.x, lo.y, hi.x, hi.y)

func _uv(p: Vector3, cut: Dictionary) -> Vector2:
	if String(cut.axis) == "z": return Vector2(p.x, p.y)
	return Vector2(p.z, p.y)

func _unuv(p: Vector2, cut: Dictionary, w: float) -> Vector3:
	if String(cut.axis) == "z": return Vector3(p.x, p.y, w)
	return Vector3(w, p.y, p.x)

# Triangle minus an axis-aligned rectangle, by four successive half-plane splits. What is left of the rectangle
# after the last split is the part to discard; everything split off before it is kept.
# Area of a triangle that lies inside a cut rectangle, clipped on its own so it does not depend on the subtraction
# being right: the two are compared, not derived from each other.
func _inside_area(a: Vector3, b: Vector3, c: Vector3, cut: Dictionary) -> float:
	var poly := [_uv(a, cut), _uv(b, cut), _uv(c, cut)]
	for pl in [[0, float(cut.u[0]), true], [0, float(cut.u[1]), false], [1, float(cut.v[0]), true], [1, float(cut.v[1]), false]]:
		var axis: int = pl[0]; var val: float = pl[1]; var keep_ge: bool = pl[2]
		var keep: Array = []
		for i in poly.size():
			var p: Vector2 = poly[i]
			var q: Vector2 = poly[(i + 1) % poly.size()]
			var dp: float = (p.x - val) if axis == 0 else (p.y - val)
			var dq: float = (q.x - val) if axis == 0 else (q.y - val)
			var p_in: bool = (dp >= 0.0) == keep_ge
			var q_in: bool = (dq >= 0.0) == keep_ge
			if p_in: keep.append(p)
			if p_in != q_in: keep.append(p.lerp(q, dp / (dp - dq)))
		poly = keep
		if poly.size() < 3: return 0.0
	var ar := 0.0
	for i in range(1, poly.size() - 1):
		ar += absf((poly[i] - poly[0]).cross(poly[i + 1] - poly[0])) * 0.5
	return ar

func _cut_tris(a: Vector3, b: Vector3, c: Vector3, cut: Dictionary) -> Array:
	var out: Array = []
	for p in _subtract_rect(a, b, c, cut):
		for i in range(1, p.size() - 1):
			out.append([p[0], p[i], p[i + 1]])
	return out

func _subtract_rect(a: Vector3, b: Vector3, c: Vector3, cut: Dictionary) -> Array:
	var w: float = a.z if String(cut.axis) == "z" else a.x
	var poly := [_uv(a, cut), _uv(b, cut), _uv(c, cut)]
	var planes := [
		[0, float(cut.u[0]), true], [0, float(cut.u[1]), false],
		[1, float(cut.v[0]), true], [1, float(cut.v[1]), false],
	]
	var inside := [poly]
	var out: Array = []
	for pl in planes:
		var axis: int = pl[0]; var val: float = pl[1]; var keep_ge: bool = pl[2]
		var next: Array = []
		for p in inside:
			var parts := _split(p, axis, val, keep_ge)
			if parts[0].size() >= 3: next.append(parts[0])
			if parts[1].size() >= 3: out.append(parts[1])
		inside = next
	var result: Array = []
	for p in out:
		var conv: Array = []
		for q in p: conv.append(_unuv(q, cut, w))
		result.append(conv)
	return result

# Splits a convex polygon by the line axis == val. [0] is the side that satisfies the plane (>= when keep_ge,
# <= otherwise), [1] is the other side.
func _split(poly: Array, axis: int, val: float, keep_ge: bool) -> Array:
	var keep: Array = []
	var other: Array = []
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		var dp: float = (p.x - val) if axis == 0 else (p.y - val)
		var dq: float = (q.x - val) if axis == 0 else (q.y - val)
		var p_in: bool = (dp >= 0.0) == keep_ge
		var q_in: bool = (dq >= 0.0) == keep_ge
		if p_in: keep.append(p)
		else: other.append(p)
		if p_in != q_in:
			var t: float = dp / (dp - dq)
			var m: Vector2 = p.lerp(q, t)
			keep.append(m); other.append(m)
	return [keep, other]

func _add(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	var base := verts.size()
	verts.append(a); verts.append(b); verts.append(c)
	for i in 3: norms.append(n)
	for i in 3: cols.append(col)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)

# How much of a window rectangle is still covered by a face of the cut mesh, on a 9 x 9 sample grid, and how much
# of the wall outside it survives (sampled just outside the rectangle on the same wall).
func _samples_inside(root: Node3D, cut: Dictionary, hist: Dictionary) -> int:
	var n := 0
	for gx in 9:
		for gy in 9:
			var u: float = lerp(float(cut.u[0]), float(cut.u[1]), (float(gx) + 0.5) / 9.0)
			var v: float = lerp(float(cut.v[0]), float(cut.v[1]), (float(gy) + 0.5) / 9.0)
			var who := _covered_by(root, cut, u, v)
			if who != "":
				n += 1
				hist[who] = int(hist.get(who, 0)) + 1
	return n

# which face covers this point, named by its depth in the wall's own axis and whether its three vertices share that
# depth (planar in the band, so the 2D subtraction could have applied) or not (sloped, and it never will)
func _covered_by(root: Node3D, cut: Dictionary, u: float, v: float) -> String:
	var meshes: Array = []
	if root is MeshInstance3D: meshes.append(root)
	meshes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or m3.mesh.get_surface_count() == 0: continue
		var arr := m3.mesh.surface_get_arrays(0)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var order: PackedInt32Array = PackedInt32Array()
		if idx != null: order = idx
		else:
			order.resize(vv.size()); for i in vv.size(): order[i] = i
		for t in range(0, order.size() - 2, 3):
			var a: Vector3 = vv[order[t]]; var b: Vector3 = vv[order[t + 1]]; var c: Vector3 = vv[order[t + 2]]
			if not _in_band(a, b, c, cut): continue
			var pa := _uv(a, cut); var pb := _uv(b, cut); var pc := _uv(c, cut)
			var d: float = (pb.y - pc.y) * (pa.x - pc.x) + (pc.x - pb.x) * (pa.y - pc.y)
			if absf(d) < 1e-12: continue
			var l1: float = ((pb.y - pc.y) * (u - pc.x) + (pc.x - pb.x) * (v - pc.y)) / d
			var l2: float = ((pc.y - pa.y) * (u - pc.x) + (pa.x - pc.x) * (v - pc.y)) / d
			var l3: float = 1.0 - l1 - l2
			if l1 > 1e-6 and l2 > 1e-6 and l3 > 1e-6:
				var w0: float = a.z if String(cut.axis) == "z" else a.x
				var w1: float = b.z if String(cut.axis) == "z" else b.x
				var w2: float = c.z if String(cut.axis) == "z" else c.x
				var flat: bool = absf(w1 - w0) < 0.001 and absf(w2 - w0) < 0.001
				if String(cut.name) == "front" and diag_prints < 6:
					diag_prints += 1
					print("CUT  still covering (%.3f,%.3f): (%.3f,%.3f,%.4f) (%.3f,%.3f,%.4f) (%.3f,%.3f,%.4f)" % [
						u, v, a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z])
				return "depth %.4f %s" % [w0, "planar" if flat else "SLOPED %.4f..%.4f" % [minf(w0, minf(w1, w2)), maxf(w0, maxf(w1, w2))]]
	return ""

func _samples_outside(root: Node3D, cut: Dictionary) -> int:
	var n := 0
	for gx in 9:
		for gy in 3:
			var u: float = lerp(float(cut.u[0]) - 0.30, float(cut.u[1]) + 0.30, float(gx) / 8.0)
			if u > float(cut.u[0]) - 0.02 and u < float(cut.u[1]) + 0.02: continue
			var v: float = lerp(float(cut.v[0]), float(cut.v[1]), (float(gy) + 0.5) / 3.0)
			if _covered(root, cut, u, v): n += 1
	return n

func _covered(root: Node3D, cut: Dictionary, u: float, v: float) -> bool:
	var meshes: Array = []
	if root is MeshInstance3D: meshes.append(root)
	meshes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or m3.mesh.get_surface_count() == 0: continue
		var arr := m3.mesh.surface_get_arrays(0)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var order: PackedInt32Array = PackedInt32Array()
		if idx != null: order = idx
		else:
			order.resize(vv.size()); for i in vv.size(): order[i] = i
		for t in range(0, order.size() - 2, 3):
			var a: Vector3 = vv[order[t]]; var b: Vector3 = vv[order[t + 1]]; var c: Vector3 = vv[order[t + 2]]
			if not _in_band(a, b, c, cut): continue
			var pa := _uv(a, cut); var pb := _uv(b, cut); var pc := _uv(c, cut)
			var d: float = (pb.y - pc.y) * (pa.x - pc.x) + (pc.x - pb.x) * (pa.y - pc.y)
			if absf(d) < 1e-12: continue
			var l1: float = ((pb.y - pc.y) * (u - pc.x) + (pc.x - pb.x) * (v - pc.y)) / d
			var l2: float = ((pc.y - pa.y) * (u - pc.x) + (pa.x - pc.x) * (v - pc.y)) / d
			var l3: float = 1.0 - l1 - l2
			if l1 > 1e-6 and l2 > 1e-6 and l3 > 1e-6: return true
	return false
