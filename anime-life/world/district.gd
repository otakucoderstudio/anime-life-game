extends Node3D
# Builds one district from data/district.json (Hotaru's master map v3). Static geometry is merged per material,
# so roads, sidewalks and markings are 3 draw calls total no matter how many roads there are.
const DATA := "res://data/district.json"
var data: Dictionary
var layout_cache := {}

func build() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_ground()
	_roads()
	_lots()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	return m

func _quad(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var a := Vector3(x0, y, z0); var b := Vector3(x1, y, z0); var c := Vector3(x1, y, z1); var d := Vector3(x0, y, z1)
	st.set_normal(Vector3.UP)
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)
	# make sure the winding faces up
func _mesh_from(st: SurfaceTool, c: Color, nm: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	mi.material_override = _mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _ground() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, -140, 140, -140, 40, 0.0)
	_mesh_from(st, Color(0.45, 0.60, 0.40), "Ground")
	var body := StaticBody3D.new(); body.name = "GroundBody"
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(280, 1, 180)
	cs.shape = bs; body.position = Vector3(0, -0.5, -50); body.add_child(cs); add_child(body)

# interval helpers: a road covers [at-w/2, at+w/2] across and [from,to] along
func _span(r: Dictionary) -> Vector2:
	return Vector2(minf(r.from, r.to), maxf(r.from, r.to))

func _cut(lo: float, hi: float, holes: Array) -> Array:
	var segs := [Vector2(lo, hi)]
	for h in holes:
		var nxt := []
		for s in segs:
			if h.y <= s.x or h.x >= s.y:
				nxt.append(s)
			else:
				if h.x > s.x: nxt.append(Vector2(s.x, h.x))
				if h.y < s.y: nxt.append(Vector2(h.y, s.y))
		segs = nxt
	return segs

func _roads() -> void:
	var rw: float = data.road_width
	var sw: float = data.sidewalk_width
	var asphalt := SurfaceTool.new(); asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walk := SurfaceTool.new(); walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := SurfaceTool.new(); paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roads: Array = data.roads
	for r in roads:
		var sp := _span(r)
		var segs := [sp]
		if r.has("gap"):
			segs = _cut(sp.x, sp.y, [Vector2(r.gap[0], r.gap[1])])
		for s in segs:
			if r.axis == "z":
				_quad(asphalt, r.at - rw / 2, r.at + rw / 2, s.x, s.y, 0.02)
			else:
				_quad(asphalt, s.x, s.y, r.at - rw / 2, r.at + rw / 2, 0.02)
	# sidewalks: both sides of every road, with holes where another road crosses
	for r in roads:
		var sp := _span(r)
		var holes := []
		for o in roads:
			if o == r or o.axis == r.axis: continue
			var osp := _span(o)
			if r.at >= osp.x - rw / 2 and r.at <= osp.y + rw / 2 and sp.x <= o.at + rw / 2 and sp.y >= o.at - rw / 2:
				holes.append(Vector2(o.at - rw / 2, o.at + rw / 2))
		var segs := _cut(sp.x, sp.y, holes)
		for s in segs:
			for side in [-1.0, 1.0]:
				var c0: float = r.at + side * rw / 2
				var c1: float = r.at + side * (rw / 2 + sw)
				var lo: float = minf(c0, c1); var hi: float = maxf(c0, c1)
				if r.axis == "z":
					_quad(walk, lo, hi, s.x, s.y, 0.12)
				else:
					_quad(walk, s.x, s.y, lo, hi, 0.12)
		# dashed centre line, skipped inside junctions
		var run := _cut(sp.x, sp.y, holes)
		for s in run:
			var p: float = s.x + 1.0
			while p + 2.0 < s.y:
				if r.axis == "z":
					_quad(paint, r.at - 0.1, r.at + 0.1, p, p + 2.0, 0.035)
				else:
					_quad(paint, p, p + 2.0, r.at - 0.1, r.at + 0.1, 0.035)
				p += 5.0
	_mesh_from(asphalt, Color(0.30, 0.31, 0.36), "Asphalt")
	_mesh_from(walk, Color(0.66, 0.64, 0.68), "Sidewalks")
	_mesh_from(paint, Color(0.95, 0.93, 0.85), "Markings")

func _lots() -> void:
	var holder := Node3D.new(); holder.name = "Lots"; add_child(holder)
	for l in data.lots:
		var path := "res://assets/models/layout/%s.glb" % l.model
		var ps = load(path)
		if ps == null:
			push_warning("missing model " + path); continue
		var inst: Node3D = ps.instantiate()
		inst.name = "L%d_%s" % [l.n, l.model]
		inst.position = Vector3(l.x, 0, l.z)
		inst.rotation_degrees.y = l.yaw
		holder.add_child(inst)
		var box := _aabb(inst)
		if box.size != Vector3.ZERO:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			bs.size = box.size * Vector3(0.96, 1, 0.96)
			cs.shape = bs; body.add_child(cs)
			holder.add_child(body)
			body.global_position = inst.to_global(box.get_center())
			body.global_rotation = inst.global_rotation

func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var a: AABB = mi.get_aabb()
		# bring into the instance's local frame
		var t: Transform3D = (n as Node3D).global_transform.affine_inverse() * mi.global_transform
		a = t * a
		out = a if first else out.merge(a)
		first = false
	return out
