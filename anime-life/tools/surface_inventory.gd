extends SceneTree
# What surfaces are actually in an interior room, for a material brief.
#
# Not a renderer and not a fix: this walks the room the game builds and reports, per mesh, the faces grouped by
# which way they point, with their area and extent. A material brief needs to say "the tread of a stair, 1.2 by
# 0.3 m, facing up", and that is a fact about triangles, not a fact about a picture.
#
#   timeout 110 xvfb-run -a -s "-screen 0 1280x720x24" Godot_v4.3-stable_linux.x86_64 --path anime-life \
#     --rendering-driver opengl3 --resolution 1280x720 -s tools/surface_inventory.gd -- --room=et_house_1_int
#
# Areas are m^2 of triangle surface, measured in the room's own frame with the floor at y 0. Facing is the
# dominant axis of each triangle's geometric normal; "slope" is anything that is not within 25 degrees of an
# axis, and it is reported with its own angle because a stair flight is nothing but slope.
var room_name := "et_house_1_int"
var m: Node

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="): room_name = a.substr(7)
	m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter(room_name, Vector3(0, 0, -40))
	for i in 90: await process_frame
	var org: Vector3 = m.interior.global_position
	print("SURF room %s origin (%.4f, %.4f, %.4f) y measured from the room floor" % [room_name, org.x, org.y, org.z])
	var total_area := 0.0
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var key := _key_for(m3)
		var gt := m3.global_transform
		var buckets := {}
		var verts := 0
		var tris := 0
		var area := 0.0
		for s in m3.mesh.get_surface_count():
			var arr := m3.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			verts += v.size()
			var order: PackedInt32Array = PackedInt32Array()
			if idx != null: order = idx
			else:
				order.resize(v.size()); for i in v.size(): order[i] = i
			for t in range(0, order.size() - 2, 3):
				var a: Vector3 = gt * v[order[t]]
				var b: Vector3 = gt * v[order[t + 1]]
				var c: Vector3 = gt * v[order[t + 2]]
				var n: Vector3 = (b - a).cross(c - a)
				var ar: float = n.length() * 0.5
				if ar < 1e-9: continue
				n = n.normalized()
				tris += 1
				area += ar
				var k := _facing(n)
				if not buckets.has(k): buckets[k] = {"tris": 0, "area": 0.0, "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9), "ysum": 0.0}
				var g: Dictionary = buckets[k]
				g.tris += 1
				g.area += ar
				g.ysum += (a.y + b.y + c.y) / 3.0 - org.y
				for p in [a, b, c]:
					var q: Vector3 = p - org
					g.lo = Vector3(minf(g.lo.x, q.x), minf(g.lo.y, q.y), minf(g.lo.z, q.z))
					g.hi = Vector3(maxf(g.hi.x, q.x), maxf(g.hi.y, q.y), maxf(g.hi.z, q.z))
		total_area += area
		var mat := "none"
		if m3.mesh.get_surface_count() > 0:
			var mm: Material = m3.mesh.surface_get_material(0)
			if mm is StandardMaterial3D:
				var sm := mm as StandardMaterial3D
				mat = "albedo (%.3f, %.3f, %.3f)" % [sm.albedo_color.r, sm.albedo_color.g, sm.albedo_color.b]
				if sm.albedo_texture != null: mat += " + texture"
		print("SURF MESH %s | %d verts, %d tris, %.2f m2 | material %s" % [key, verts, tris, area, mat])
		var keys := buckets.keys()
		keys.sort()
		for k in keys:
			var g2: Dictionary = buckets[k]
			print("SURF   %-10s %5d tris %7.2f m2  y %6.2f..%6.2f (mean %5.2f)  x %6.2f..%6.2f  z %6.2f..%6.2f" % [
				k, g2.tris, g2.area, g2.lo.y, g2.hi.y, g2.ysum / float(g2.tris),
				g2.lo.x, g2.hi.x, g2.lo.z, g2.hi.z])
		_report_components(m3, gt, org, key)
		_report_groups(m3, gt, org, key)
	print("SURF total %.2f m2 of surface in the room" % total_area)
	quit()

# A room is built out of pieces, and a piece is what a brief names: one tread, one riser, one stringer, one wall.
# Triangles that share a vertex position belong to the same piece, which is the same instrument tests/etpieces.gd
# uses to find the objects in a room.
func _report_components(mi: MeshInstance3D, gt: Transform3D, org: Vector3, key: String) -> void:
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx = arr[Mesh.ARRAY_INDEX]
	var order: PackedInt32Array = PackedInt32Array()
	if idx != null: order = idx
	else:
		order.resize(v.size())
		for i in v.size(): order[i] = i
	var parent := PackedInt32Array(); parent.resize(v.size())
	for i in v.size(): parent[i] = i
	var pos_key := {}
	for i in v.size():
		var k := "%.3f,%.3f,%.3f" % [v[i].x, v[i].y, v[i].z]
		if pos_key.has(k): parent[i] = pos_key[k]
		else: pos_key[k] = i
	for t in range(0, order.size() - 2, 3):
		var a: int = order[t]; var b: int = order[t + 1]; var c: int = order[t + 2]
		_union(parent, a, b); _union(parent, a, c)
	var comps := {}
	for t in range(0, order.size() - 2, 3):
		var a: int = order[t]; var b: int = order[t + 1]; var c: int = order[t + 2]
		var r := _find(parent, a)
		var pa: Vector3 = gt * v[a] - org
		var pb: Vector3 = gt * v[b] - org
		var pc: Vector3 = gt * v[c] - org
		var n: Vector3 = (pb - pa).cross(pc - pa)
		var ar: float = n.length() * 0.5
		if ar < 1e-9: continue
		n = n.normalized()
		if not comps.has(r): comps[r] = {"tris": 0, "area": 0.0, "lo": Vector3(1e9,1e9,1e9), "hi": Vector3(-1e9,-1e9,-1e9), "face": {}, "verts": 0}
		var g: Dictionary = comps[r]
		g.tris += 1; g.area += ar
		var f := _facing(n)
		g.face[f] = int(g.face.get(f, 0)) + 1
		for q in [pa, pb, pc]:
			g.lo = Vector3(minf(g.lo.x,q.x), minf(g.lo.y,q.y), minf(g.lo.z,q.z))
			g.hi = Vector3(maxf(g.hi.x,q.x), maxf(g.hi.y,q.y), maxf(g.hi.z,q.z))
	var list: Array = []
	for r in comps: list.append(comps[r])
	list.sort_custom(func(a, b): return float(a.area) > float(b.area))
	print("SURF PIECES %s: %d pieces over 0.05 m2" % [key, list.size()])
	for g in list:
		if float(g.area) < 0.05: continue
		var best := "?"; var bn := -1
		for f in g.face:
			if int(g.face[f]) > bn: bn = int(g.face[f]); best = f
		print("SURF   piece %6.2f m2 %4d tris  face %-8s  y %5.2f..%5.2f  x %5.2f..%5.2f  z %5.2f..%5.2f" % [
			g.area, g.tris, best, g.lo.y, g.hi.y, g.lo.x, g.hi.x, g.lo.z, g.hi.z])


# The same pieces, grouped by shape and facing, because that is the form a material brief takes: "six of these,
# 0.90 by 0.30 by 0.25, top facing up" is one decision for a designer; six separate rows are six.
func _report_groups(mi: MeshInstance3D, gt: Transform3D, org: Vector3, key: String) -> void:
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx = arr[Mesh.ARRAY_INDEX]
	var order: PackedInt32Array = PackedInt32Array()
	if idx != null: order = idx
	else:
		order.resize(v.size())
		for i in v.size(): order[i] = i
	var parent := PackedInt32Array(); parent.resize(v.size())
	for i in v.size(): parent[i] = i
	var seen := {}
	for i in v.size():
		var k := "%.3f,%.3f,%.3f" % [v[i].x, v[i].y, v[i].z]
		if seen.has(k): parent[i] = seen[k]
		else: seen[k] = i
	for t in range(0, order.size() - 2, 3):
		_union(parent, order[t], order[t + 1]); _union(parent, order[t], order[t + 2])
	var comps := {}
	for t in range(0, order.size() - 2, 3):
		var a: int = order[t]; var b: int = order[t + 1]; var c: int = order[t + 2]
		var r := _find(parent, a)
		var pa: Vector3 = gt * v[a] - org
		var pb: Vector3 = gt * v[b] - org
		var pc: Vector3 = gt * v[c] - org
		var n: Vector3 = (pb - pa).cross(pc - pa)
		var ar: float = n.length() * 0.5
		if ar < 1e-9: continue
		n = n.normalized()
		if not comps.has(r): comps[r] = {"tris": 0, "area": 0.0, "lo": Vector3(1e9,1e9,1e9), "hi": Vector3(-1e9,-1e9,-1e9), "face": {}}
		var g: Dictionary = comps[r]
		g.tris += 1; g.area += ar
		var f := _facing(n)
		g.face[f] = int(g.face.get(f, 0)) + 1
		for q in [pa, pb, pc]:
			g.lo = Vector3(minf(g.lo.x,q.x), minf(g.lo.y,q.y), minf(g.lo.z,q.z))
			g.hi = Vector3(maxf(g.hi.x,q.x), maxf(g.hi.y,q.y), maxf(g.hi.z,q.z))
	var groups := {}
	for r in comps:
		var g2: Dictionary = comps[r]
		if float(g2.area) < 0.05: continue
		var d: Vector3 = g2.hi - g2.lo
		var best := "?"; var bn := -1
		for f in g2.face:
			if int(g2.face[f]) > bn: bn = int(g2.face[f]); best = f
		var gk := "%s %4.2f x %4.2f x %4.2f  %s" % [_shape(d), d.x, d.y, d.z, best]
		if not groups.has(gk): groups[gk] = {"n": 0, "area": 0.0, "tris": 0, "lo": g2.lo, "hi": g2.hi}
		var gg: Dictionary = groups[gk]
		gg.n += 1; gg.area += g2.area; gg.tris += g2.tris
		gg.lo = Vector3(minf(gg.lo.x,g2.lo.x), minf(gg.lo.y,g2.lo.y), minf(gg.lo.z,g2.lo.z))
		gg.hi = Vector3(maxf(gg.hi.x,g2.hi.x), maxf(gg.hi.y,g2.hi.y), maxf(gg.hi.z,g2.hi.z))
	print("SURF GROUPS %s" % key)
	var ks := groups.keys()
	ks.sort()
	for gk in ks:
		var gg2: Dictionary = groups[gk]
		print("SURF   %-30s x%-3d %7.2f m2 %5d tris   y %5.2f..%5.2f  x %5.2f..%5.2f  z %5.2f..%5.2f" % [
			gk, gg2.n, gg2.area, gg2.tris, gg2.lo.y, gg2.hi.y, gg2.lo.x, gg2.hi.x, gg2.lo.z, gg2.hi.z])

func _shape(d: Vector3) -> String:
	var mn := minf(d.x, minf(d.y, d.z))
	var mx := maxf(d.x, maxf(d.y, d.z))
	if mn <= 0.06 and mx >= 0.4: return "plate"
	if d.y >= 0.3 and d.x <= 0.2 and d.z <= 0.2: return "post"
	if d.y <= 0.4 and d.x >= 0.4 and d.z >= 0.4: return "slab"
	return "block"

func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a); var rb := _find(parent, b)
	if ra != rb: parent[rb] = ra

func _facing(n: Vector3) -> String:
	var ax := absf(n.x); var ay := absf(n.y); var az := absf(n.z)
	var hi := maxf(ax, maxf(ay, az))
	if hi < 0.906:      # more than 25 degrees off every axis
		var deg := rad_to_deg(asin(clampf(ay, 0.0, 1.0)))
		return "slope%02d" % int(round(deg / 5.0) * 5)
	if hi == ay: return "up" if n.y > 0.0 else "down"
	if hi == ax: return "+x" if n.x > 0.0 else "-x"
	return "+z" if n.z > 0.0 else "-z"

func _key_for(mi: MeshInstance3D) -> String:
	var nm := String(mi.name)
	if not nm.begins_with("@"): return nm
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	return "auto %d verts at %.2f,%.2f,%.2f" % [v.size(), v[0].x, v[0].y, v[0].z]
