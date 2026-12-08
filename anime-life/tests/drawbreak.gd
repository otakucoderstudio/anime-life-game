extends SceneTree
# WHERE THE DRAW CALLS COME FROM at one spot: the renderer's own total, then the visible geometry nodes grouped by the
# system that owns them (the first two path segments under main). DRAWBREAK_SPOT picks the point, DRAWBREAK_HOUR the clock.
var SPOTS := {"spawn": Vector3(0, 0.1, 0), "alley_x": Vector3(-35, 0.1, 56), "alley_z": Vector3(-45, 0.1, 100), "alley_e": Vector3(35, 0.1, 150)}
func _initialize():
	var spot := OS.get_environment("DRAWBREAK_SPOT"); if spot == "": spot = "alley_z"
	var hour := float(OS.get_environment("DRAWBREAK_HOUR")); if hour <= 0.0: hour = 22.0
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var dn = m.daynight; dn.set_process(false); dn.set_physics_process(false); dn.hour = hour; dn.apply()
	m.player.global_position = SPOTS[spot]; m.player.set_physics_process(true)
	for i in 10: await process_frame
	var rs := RenderingServer
	var total: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var groups := {}
	var cam: Camera3D = m.player.get_node_or_null("Camera3D")
	if cam == null:
		for c in m.player.find_children("*", "Camera3D", true, false): cam = c; break
	for g in m.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree(): continue
		var path := String(m.get_path_to(gi))
		var parts := path.split("/")
		var key: String = parts[0] if parts.size() == 1 else parts[0] + "/" + parts[1]
		# a MultiMesh instance is one draw per surface; a plain MeshInstance3D is one per surface too
		var surfaces := 1
		if gi is MultiMeshInstance3D:
			var mm := (gi as MultiMeshInstance3D).multimesh
			if mm != null and mm.mesh != null: surfaces = mm.mesh.get_surface_count()
		elif gi is MeshInstance3D:
			var me := (gi as MeshInstance3D).mesh
			if me != null: surfaces = me.get_surface_count()
		groups[key] = int(groups.get(key, 0)) + surfaces
	print("DRAWBREAK spot=%s hour=%.1f total_draws=%d prims=%d" % [spot, hour, total, prims])
	var arr := []
	for k in groups: arr.append([groups[k], k])
	arr.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(14, arr.size()): print("DRAWBREAK   %4d  %s" % [arr[i][0], arr[i][1]])
	quit()
