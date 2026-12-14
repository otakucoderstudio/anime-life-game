# TOWER DOORWAY MEASUREMENT: does world/shells.gd _tower_door() find the door the leaf hangs in?
#
# The defect this pins: _collect() takes every vertex of every mesh, INCLUDING THE DOOR LEAF, which since the door kit is a
# node of its own. On tower_g_20m_v1_4 the leaf's own 438 columns at the outermost z bin sliced the real opening into
# slivers, and the first gap that satisfied 0.8..1.6 m with |cx| <= 1.6 was the space between the LEAF'S EDGE and a wall
# column - model x 0.9987, width 1.0026, on solid facade. The trigger door_for() builds from that point would stand 1.00 m
# from the door it is meant to be in front of, on a wall. Latent only while no lot passes the entry gate; the first
# seamless lot makes it real.
#
# WHAT IS CHECKED, PER TOWER, all ten files named in data/towers_g.json:
#   1. the tower carries a leaf node (the same AABB shape test world/shells.gd facade_leaf() uses);
#   2. _tower_door() measures a doorway at all;
#   3. that doorway is the LEAF'S OWN OPENING: its centre within 0.05 m of the leaf's centre in x, and its width within
#      0.15 m of the leaf's width. A door measured a metre away fails here;
#   5. THE MEASUREMENT DOES NOT FOLLOW THE LEAF: the same tower with its leaf translated 0.50 m along x must measure the
#      same doorway. This is the check that the leaf exclusion earns its place - without it the leaf's own columns are in
#      the histogram and the answer moves with the leaf's pose.
#   4. the measured doorway is an APERTURE in the wall: a ray from the street through its centre, with the leaf excluded,
#      reaches more than 1.0 m past the door plane at y 1.00 and y 1.90. A blind recess fails here.
# Every check reports its number whether it passes or not; the run exits 0 only if all four hold on all ten.
#
# The tower files are read through GLTFDocument, so this runs without the project's import cache and without a renderer; the
# measurement under test is shells.gd _collect_wall() plus _door_from_points(), the same two the game calls.
#
#   xvfb-run -a godot --path . -s tests/_towerdoor.gd
extends SceneTree

const TG := "res://data/towers_g.json"
const LEAF_TOL_X := 0.05
const LEAF_TOL_W := 0.15
const APERTURE_MIN := 1.0

func _scene(path: String) -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK: return null
	return doc.generate_scene(st)

func _leaf_like(s: Vector3) -> bool:
	var wide: float = maxf(s.x, s.z); var thin: float = minf(s.x, s.z)
	return s.y >= 1.85 and s.y <= 2.10 and wide >= 0.85 and wide <= 1.15 and thin <= 0.20

func _crossings(tris: Array, from: Vector3, dir: Vector3) -> Array:
	var hits := []
	for t in tris:
		var p = Geometry3D.ray_intersects_triangle(from, dir, t[0], t[1], t[2])
		if p != null: hits.append((p as Vector3).distance_to(from))
	hits.sort()
	return hits

func _initialize() -> void:
	var tg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TG))
	var assets := {}
	for k in tg:
		assets[String(tg[k].asset)] = true
	var names := assets.keys(); names.sort()
	var shells: Node = load("res://world/shells.gd").new()
	root.add_child(shells)
	var fails := 0
	for an in names:
		var tp := "res://assets/models/towers/%s.glb" % an
		var root3 := _scene(tp)
		if root3 == null:
			print("TOWERDOOR %s: could not read the file" % an); fails += 1; continue
		var wall := []; var leaf := []
		var lx := Vector2(1e9, -1e9); var ly := Vector2(1e9, -1e9)
		for mi in root3.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D)
			if m.mesh == null: continue
			var is_leaf: bool = _leaf_like(m.get_aabb().size)
			for s in m.mesh.get_surface_count():
				var arr := m.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix = arr[Mesh.ARRAY_INDEX]
				if is_leaf:
					for p in v:
						var w: Vector3 = m.transform * p
						leaf.append(w)
						lx = Vector2(minf(lx.x, w.x), maxf(lx.y, w.x)); ly = Vector2(minf(ly.x, w.y), maxf(ly.y, w.y))
				else:
					if ix == null:
						for i in range(0, v.size(), 3): wall.append([m.transform * v[i], m.transform * v[i + 1], m.transform * v[i + 2]])
					else:
						for k in range(0, ix.size(), 3): wall.append([m.transform * v[ix[k]], m.transform * v[ix[k + 1]], m.transform * v[ix[k + 2]]])
		var wpts: Array[Vector3] = []
		shells._collect(root3, wpts)
		var door: Dictionary = shells._door_from_points(wpts)
		# check 5: move the leaf and measure again. The doorway is a property of the wall, so it must not move with it.
		var leaf_mi: MeshInstance3D = null
		for mi in root3.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).mesh != null and _leaf_like((mi as MeshInstance3D).get_aabb().size):
				leaf_mi = mi as MeshInstance3D; break
		var ok_stable := true
		var moved_note := "no leaf to move"
		if leaf_mi != null:
			leaf_mi.position.x += 0.50
			var wpts2: Array[Vector3] = []
			shells._collect(root3, wpts2)
			var door2: Dictionary = shells._door_from_points(wpts2)
			ok_stable = bool(door2.measured) and absf(float(door2.x) - float(door.x)) <= 0.05 and absf(float(door2.w) - float(door.w)) <= 0.05
			moved_note = "leaf moved +0.50 x -> door x %+.4f w %.4f (was %+.4f %.4f)" % [float(door2.x), float(door2.w), float(door.x), float(door.w)]
		var leaf_w: float = lx.y - lx.x
		var leaf_c: float = (lx.x + lx.y) * 0.5
		var ok_leaf: bool = leaf.size() > 0
		var ok_meas: bool = bool(door.measured)
		var ok_centre: bool = ok_leaf and ok_meas and absf(float(door.x) - leaf_c) <= LEAF_TOL_X
		var ok_width: bool = ok_leaf and ok_meas and absf(float(door.w) - leaf_w) <= LEAF_TOL_W
		# the aperture test, on the measured doorway, leaf excluded: straight in along the face normal
		var nrm := Vector3(0, 0, 1 if int(door.face) > 0 else -1)
		var ok_ap := false
		var ap_note := "not tested"
		if ok_meas:
			var o: Vector3 = Vector3(float(door.x), 1.00, float(door.z)) + nrm * 1.5
			var o2: Vector3 = Vector3(float(door.x), 1.90, float(door.z)) + nrm * 1.5
			var h1 := _crossings(wall, o, -nrm)
			var h2 := _crossings(wall, o2, -nrm)
			var d1: float = 1e9 if h1.is_empty() else 1.5 - float(h1[0])
			var d2: float = 1e9 if h2.is_empty() else 1.5 - float(h2[0])
			# d is measured from the street side: a crossing AT the door plane gives 0, one deep inside the building gives a
			# negative number. An aperture is a first crossing well past the plane; a blind recess stops at or before it.
			ok_ap = d1 < -APERTURE_MIN and d2 < -APERTURE_MIN
			ap_note = "first wall y1.00 %.3f m past the door plane, y1.90 %.3f" % [-d1, -d2]
		var line := "TOWERDOOR %-24s leaf %s x %.4f..%.4f (w %.4f c %+.4f) | door x %+.4f z %+.4f w %.4f face %+d measured %s | %s" % [an, "yes" if ok_leaf else "NO", lx.x, lx.y, leaf_w, leaf_c, float(door.x), float(door.z), float(door.w), int(door.face), str(ok_meas), ap_note]
		var ok: bool = ok_leaf and ok_meas and ok_centre and ok_width and ok_ap and ok_stable
		if not ok: fails += 1
		print("%s | leaf-pose %s %s" % [line, moved_note, "PASS" if ok else "FAIL"])
		if not ok:
			print("TOWERDOOR %s: leaf %s, measured %s, centre within %.2f %s, width within %.2f %s, aperture %s, leaf-pose stable %s" % [an, str(ok_leaf), str(ok_meas), LEAF_TOL_X, str(ok_centre), LEAF_TOL_W, str(ok_width), str(ok_ap), str(ok_stable)])
		root3.free()
	print("TOWERDOOR towers=%d fails=%d %s" % [names.size(), fails, "PASS" if fails == 0 else "FAIL"])
	quit(0 if fails == 0 else 1)
