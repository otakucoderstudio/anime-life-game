extends SceneTree
# Add a GROUND-FLOOR side window to a shop shell by copying her own upper-storey window geometry down, into a DERIVED
# copy beside her file. Her delivered GLB is never modified: the output is a separate artefact that a placement or a
# spec can point at, so a re-delivery from her never fights this and the diff is one line.
#
# WHY A COPY AND NOT NEW GEOMETRY: the brief is drawn windows, no cut, no shell change. Copying her own window - the
# surround box and the glazed panel, same vertices, same vertex colours, same material - keeps the new window identical
# to the one above it by construction, so there is no second design of window in the town.
#
# THE SIDE MATTERS. Measured on both shop shells: the +X side carries two drawn windows on the upper storey, on a box
# that stands proud of the wall plane x 3.1000 out to x 3.5950, and NOTHING on the ground floor. The -X side carries no
# window on the outside at all: the assemblies at x -2.6900..-2.7950 sit 0.3 m inside the -3.1000 wall plane and a side
# render of the shell shows a blank wall at both storeys. So this tool only ever copies the +X windows, and a -X side
# window would be an invention rather than a copy - that is a decision for design, not for this tool.
#
#   timeout 110 xvfb-run -a -s "-screen 0 1280x720x24" Godot_v4.3-stable_linux.x86_64 --path anime-life \
#     --rendering-driver opengl3 --resolution 1280x720 -s tools/add_shell_windows.gd -- --house=et_house_3_shop_flat
const DROP := 3.00          # upper storey window sill 4.2300 lands at 1.2300, the ground-floor sill the four houses use
const BAND_Y := [4.10, 5.70] # the upper window assembly, nothing else lives in this band on the +X side
const BAND_Z := [-2.50, 1.60]
const OUTER_X := 3.00        # +X window box only; the -X assemblies sit at -2.69..-2.795 and are not visible outside

var house := "et_house_3_shop_flat"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--house="): house = a.substr(8)
	var src := "res://assets/models/easttown/%s.glb" % house
	var dst := "res://assets/models/easttown/%s_win.glb" % house
	var inst: Node3D = (load(src) as PackedScene).instantiate()
	root.add_child(inst)
	for i in 4: await process_frame
	var out_root := Node3D.new(); out_root.name = house + "_win"
	var meshes: Array = []
	if inst is MeshInstance3D: meshes.append(inst)
	meshes.append_array(inst.find_children("*", "MeshInstance3D", true, false))
	var src_area := 0.0
	var out_area := 0.0
	var copied := 0
	var tris_before := 0
	var tris_after := 0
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
			var verts := PackedVector3Array(); var norms := PackedVector3Array()
			var cols := PackedColorArray(); var out_idx := PackedInt32Array()
			var add_v := PackedVector3Array(); var add_n := PackedVector3Array()
			var add_c := PackedColorArray(); var add_idx := PackedInt32Array()
			for t in range(0, order.size() - 2, 3):
				var a := v[order[t]]; var b := v[order[t + 1]]; var c := v[order[t + 2]]
				var na := nn[order[t]] if nn.size() > order[t] else Vector3.UP
				var ca := Color(1, 1, 1, 1)
				if cc != null and (cc as PackedColorArray).size() > order[t]: ca = (cc as PackedColorArray)[order[t]]
				var ar := 0.5 * (b - a).cross(c - a).length()
				src_area += ar
				_add(verts, norms, cols, out_idx, a, b, c, na, ca)
				tris_before += 1
				if _is_upper_side_window(a, b, c):
					var dy := Vector3(0, -DROP, 0)
					_add(add_v, add_n, add_c, add_idx, a + dy, b + dy, c + dy, na, ca)
					copied += 1
			# the copies go into the SAME surface, so they inherit the same material and vertex colour treatment
			var off := verts.size()
			verts.append_array(add_v); norms.append_array(add_n); cols.append_array(add_c)
			for i in add_idx: out_idx.append(i + off)
			for i in out_idx.size() / 3:
				var a2 := verts[out_idx[i * 3]]; var b2 := verts[out_idx[i * 3 + 1]]; var c2 := verts[out_idx[i * 3 + 2]]
				out_area += 0.5 * (b2 - a2).cross(c2 - a2).length()
			tris_after += out_idx.size() / 3
			if verts.is_empty(): continue
			var newarr := []; newarr.resize(Mesh.ARRAY_MAX)
			newarr[Mesh.ARRAY_VERTEX] = verts
			newarr[Mesh.ARRAY_NORMAL] = norms
			newarr[Mesh.ARRAY_COLOR] = cols
			newarr[Mesh.ARRAY_INDEX] = out_idx
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, newarr)
			if m3.mesh.surface_get_material(s) != null: am.surface_set_material(s, m3.mesh.surface_get_material(s))
			var out := MeshInstance3D.new(); out.name = String(m3.name); out.mesh = am
			out.transform = m3.transform
			out_root.add_child(out)
	print("WIN %s: %d triangles copied down, %d -> %d triangles, area %.4f -> %.4f (+%.4f)" % [
		house, copied, tris_before, tris_after, src_area, out_area, out_area - src_area])
	if copied == 0:
		print("WIN refusing to write: nothing matched the upper side-window band, so the output would be a copy of the input")
		quit(1); return
	var st := GLTFState.new()
	var doc := GLTFDocument.new()
	var err := doc.append_from_scene(out_root, st)
	if err != OK: print("WIN append_from_scene failed %d" % err); quit(1); return
	err = doc.write_to_filesystem(st, ProjectSettings.globalize_path(dst))
	if err != OK: print("WIN write failed %d" % err); quit(1); return
	print("WIN wrote %s sha256 %s" % [dst, FileAccess.get_sha256(dst)])
	quit()

# A triangle belongs to the upper side window when it faces along x, sits on the +X window box, and lies inside the
# upper storey band. The wall itself is excluded by the band: its quad runs y 0.2000..6.2000 and so cannot fit inside
# 4.10..5.70. The front-window trims at z -3.40 are excluded by the z band.
func _is_upper_side_window(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-12: return false
	n = n.normalized()
	if absf(n.x) < 0.9: return false
	var cx := (a.x + b.x + c.x) / 3.0
	if cx < OUTER_X: return false
	var ymin := minf(a.y, minf(b.y, c.y)); var ymax := maxf(a.y, maxf(b.y, c.y))
	if ymin < BAND_Y[0] or ymax > BAND_Y[1]: return false
	var zmin := minf(a.z, minf(b.z, c.z)); var zmax := maxf(a.z, maxf(b.z, c.z))
	if zmin < BAND_Z[0] or zmax > BAND_Z[1]: return false
	return true

func _add(vv: PackedVector3Array, nn2: PackedVector3Array, cc2: PackedColorArray, ii: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, na: Vector3, ca: Color) -> void:
	var base := vv.size()
	vv.append(a); vv.append(b); vv.append(c)
	nn2.append(na); nn2.append(na); nn2.append(na)
	cc2.append(ca); cc2.append(ca); cc2.append(ca)
	ii.append(base); ii.append(base + 1); ii.append(base + 2)
