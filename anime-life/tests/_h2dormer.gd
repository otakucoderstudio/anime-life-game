# THE DORMER, AIMED AT ITS OWN FLAGGED VERTICES. The bake writes 72 of this mesh's 1874 vertices unoccluded at 1.0
# because they carry her old material flag in COLOR_0 alpha. Aiming at the mesh's AABB is aiming at a 7 x 8 x 8 box
# that also holds the roof, so this reads the SOURCE mesh the loader kept (meta ao_source_mesh), takes the vertices
# whose alpha is above 0.05, and puts the camera on their centroid. Two shots, same camera: the bake as shipped, then
# ao_force 1.0, so the flagged vertices can be seen against their own geometry with the occlusion taken out.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_2_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	var dm: MeshInstance3D = null
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		if String((mi as MeshInstance3D).name).contains("dormer"): dm = mi as MeshInstance3D
	if dm == null:
		print("DORMER not found"); quit(1); return
	var src: Mesh = dm.get_meta("ao_source_mesh", null)
	print("DORMER source mesh kept on the node: %s" % (str(src != null)))
	if src == null: quit(1); return
	var arr: Array = src.surface_get_arrays(0)
	var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var vc: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	print("DORMER source: %d verts, %d colours" % [vp.size(), vc.size()])
	var flagged := 0
	var sum := Vector3.ZERO
	var lo := Vector3(1e9, 1e9, 1e9); var hi := Vector3(-1e9, -1e9, -1e9)
	var alphas := {}
	for i in vp.size():
		if vc.size() == vp.size() and vc[i].a > 0.05:
			flagged += 1
			sum += vp[i]
			lo = Vector3(minf(lo.x, vp[i].x), minf(lo.y, vp[i].y), minf(lo.z, vp[i].z))
			hi = Vector3(maxf(hi.x, vp[i].x), maxf(hi.y, vp[i].y), maxf(hi.z, vp[i].z))
			alphas[snappedf(vc[i].a, 0.001)] = true
	print("DORMER flagged %d of %d verts, alpha values %s" % [flagged, vp.size(), str(alphas.keys())])
	if flagged == 0: quit(1); return
	var lc: Vector3 = sum / float(flagged)
	var wc: Vector3 = dm.global_transform * lc
	print("DORMER flagged centroid local (%.3f,%.3f,%.3f) world (%.3f,%.3f,%.3f), span local (%.3f,%.3f,%.3f)" % [lc.x, lc.y, lc.z, wc.x, wc.y, wc.z, hi.x - lo.x, hi.y - lo.y, hi.z - lo.z])
	var p = m.player
	# the flagged set is a flat horizontal sheet 4.53 x 3.26 m, 0.098 thick, at local y 4.05 - a ceiling, not a roof
	# face. Seen from below is how a player meets it, so the camera stands under it and looks up.
	var eye: Vector3 = wc + Vector3(0.0, -0.55, 0.0)
	p.teleport(eye)
	p.yaw = 0.0
	if p.get("pitch") != null: p.set("pitch", 1.45)
	for i: int in 12: await process_frame
	await _shot("/tmp/flag_baked.png")
	print("DORMER baked shot from (%.2f,%.2f,%.2f)" % [eye.x, eye.y, eye.z])
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var sm: Material = m3.material_override
		if sm is ShaderMaterial and (sm as ShaderMaterial).shader != null and String((sm as ShaderMaterial).shader.resource_path).contains("interior_ao"):
			(sm as ShaderMaterial).set_shader_parameter("ao_force", 1.0)
	await _shot("/tmp/flag_aoneutral.png")
	print("DORMER ao_force 1.0 shot")
	quit(0)
