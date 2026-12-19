# THE OPEN ROOM'S PALETTE GEOMETRY, AS A SIGNATURE. Two runs of the same code do not produce the same pixels in this scene
# (measured: 16% of the frame differs, max 245), so a cross-run pixel diff cannot prove the open room is unchanged. This
# proves it on the data instead: every triangle of the palette pass and of the glow pass, as position, normal and colour,
# sorted, hashed. If the glow split is truly invisible when the windows are open, the union of the two is the old pass.
extends SceneTree
func _tris(mi: MeshInstance3D) -> PackedStringArray:
	var out := PackedStringArray()
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0: return out
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for t: int in v.size() / 3:
		var parts := PackedStringArray()
		for k: int in 3:
			var i: int = t * 3 + k
			parts.append("%.4f,%.4f,%.4f|%.4f,%.4f,%.4f|%.4f,%.4f,%.4f" % [v[i].x, v[i].y, v[i].z, n[i].x, n[i].y, n[i].z, c[i].r, c[i].g, c[i].b])
		out.append(",".join(parts))
	return out
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await process_frame
	m.enter("cafe", Vector3(9.6, 0.0, -4.0))
	for i: int in 30: await process_frame
	var pal := m.interior.get_node_or_null("TexPalette") as MeshInstance3D
	var glw := m.interior.get_node_or_null("TexGlow") as MeshInstance3D
	var tp := _tris(pal); var tg := _tris(glw)
	var both := PackedStringArray(); both.append_array(tp); both.append_array(tg); both.sort()
	var mat_pal := pal.material_override as StandardMaterial3D if pal != null else null
	var mat_glw := glw.material_override as StandardMaterial3D if glw != null else null
	print("GLOWSIG palette_tris=%d glow_tris=%d union_tris=%d" % [tp.size(), tg.size(), both.size()])
	print("GLOWSIG palette_sha=%s" % "\n".join(tp).sha256_text())
	print("GLOWSIG union_sha=%s" % "\n".join(both).sha256_text())
	if mat_pal != null and mat_glw != null:
		print("GLOWSIG same_material=%s vcol=%s alb=(%.2f,%.2f,%.2f) cull=%d" % [str(mat_pal == mat_glw), str(mat_glw.vertex_color_use_as_albedo), mat_glw.albedo_color.r, mat_glw.albedo_color.g, mat_glw.albedo_color.b, int(mat_glw.cull_mode)])
	quit(0)
