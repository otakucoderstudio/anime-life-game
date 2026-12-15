# EVERY TOWER'S DOORWAY, IN ONE TABLE: sill height, clear height from sill to lintel, and the gap between the wall's inner
# face and its outer plane (the join a stoop has to bridge). All ten files named in data/towers_g.json, read through
# GLTFDocument, no import cache and no renderer.
#   xvfb-run -a godot --path . -s tests/_doorheights.gd
extends SceneTree
const PLAYER_H := 1.5179

func _scene(path: String) -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK: return null
	return doc.generate_scene(st)

func _leaf_like(a: Vector3) -> bool:
	var wide: float = maxf(a.x, a.z); var thin: float = minf(a.x, a.z)
	return a.y >= 1.85 and a.y <= 2.10 and wide >= 0.85 and wide <= 1.15 and thin <= 0.20

func _initialize() -> void:
	var tg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/towers_g.json"))
	var seen := {}
	for k in tg: seen[String(tg[k].asset)] = true
	var names := seen.keys(); names.sort()
	var shells: Node = load("res://world/shells.gd").new()
	print("DOORHEIGHTS tower | door x z w | sill | lintel | clear | player %.4f | inner - outer" % PLAYER_H)
	for an in names:
		var path := "res://assets/models/towers/%s.glb" % an
		var sc := _scene(path)
		if sc == null: print("DOORHEIGHTS %s: unreadable" % an); continue
		var pts: Array[Vector3] = []
		shells._collect(sc, pts)
		var door: Dictionary = shells._door_from_points(pts)
		var tris := []
		var inner := -1e9; var outer := 1e9
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D)
			if m.mesh == null: continue
			var is_leaf: bool = _leaf_like(m.get_aabb().size)
			for s in m.mesh.get_surface_count():
				var arr := m.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix = arr[Mesh.ARRAY_INDEX]
				if not is_leaf:
					if ix == null:
						for i in range(0, v.size(), 3): tris.append([m.transform*v[i], m.transform*v[i+1], m.transform*v[i+2]])
					else:
						for k2 in range(0, ix.size(), 3): tris.append([m.transform*v[ix[k2]], m.transform*v[ix[k2+1]], m.transform*v[ix[k2+2]]])
				for p in v:
					var w: Vector3 = m.transform * p
					if absf(w.x - float(door.x)) < 0.55 and w.z < float(door.z) + 0.6 and w.z > float(door.z) - 0.7:
						inner = maxf(inner, w.z); outer = minf(outer, w.z)
		var sill := -1.0; var lintel := -1.0
		for y10 in range(2, 56):
			var y: float = float(y10) * 0.05
			var o := Vector3(float(door.x), y, float(door.z) - 1.2)
			var n := 0
			for t in tris:
				if Geometry3D.ray_intersects_triangle(o, Vector3(0, 0, 1), t[0], t[1], t[2]) != null: n += 1
			if n == 1:
				if sill < 0.0: sill = y
				lintel = y
		var clear: float = lintel - sill if sill > 0.0 and lintel > 0.0 else -1.0
		print("DOORHEIGHTS %-24s | %+.4f %.4f %.4f | %.2f | %.2f | %.2f | %s | %.3f" % [an, float(door.x), float(door.z), float(door.w), sill, lintel, clear, ("fits" if clear >= PLAYER_H else "TOO SHORT by %.2f" % (PLAYER_H - clear)), inner - outer])
		sc.free()
	quit()
