class_name WaterBuilder
extends RefCounted
# Builds a water mesh for any outline (marina basin, river, lake, sea strip).
# outline: closed polygon in WORLD XZ metres (x,z) as PackedVector2Array.
# Vertex COLOR.r = depth 0 (shore) .. 1 (deep) from the distance to the outline, so the
# shader gets colour gradient + edge foam with no depth texture.
# Usage:
#   var mi := WaterBuilder.build(poly, load("res://water/materials/water_full.tres"))
#   add_child(mi)
static func build(outline: PackedVector2Array, mat: Material, level := -0.35, cell := 2.0, shore_width := 10.0, overlap := 1) -> MeshInstance3D:
	var mn := Vector2(INF, INF); var mx := Vector2(-INF, -INF)
	for p in outline:
		mn = mn.min(p); mx = mx.max(p)
	var nx := int(ceil((mx.x - mn.x) / cell)) + 2
	var nz := int(ceil((mx.y - mn.y) / cell)) + 2
	var o := mn - Vector2(cell, cell)
	var depth := PackedFloat32Array(); depth.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			var p := o + Vector2(i, j) * cell
			var d := _edge_dist(outline, p)
			if not Geometry2D.is_point_in_polygon(p, outline): d = 0.0
			depth[j * (nx + 1) + i] = clampf(d / shore_width, 0.0, 1.0)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz:
		for i in nx:
			var c := o + (Vector2(i, j) + Vector2(0.5, 0.5)) * cell
			var keep := Geometry2D.is_point_in_polygon(c, outline)
			if not keep and overlap > 0:
				# keep ring of cells touching the outline so water tucks under the bank
				for k in [Vector2(i, j), Vector2(i + 1, j), Vector2(i, j + 1), Vector2(i + 1, j + 1)]:
					if Geometry2D.is_point_in_polygon(o + k * cell, outline): keep = true
			if not keep: continue
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var ii: int = i + q[0]; var jj: int = j + q[1]
				var d := depth[jj * (nx + 1) + ii]
				st.set_color(Color(d, 0, 0, 0.5))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(o.x + ii * cell, level, o.y + jj * cell))
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new(); mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _edge_dist(poly: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		best = minf(best, p.distance_to(q))
	return best
