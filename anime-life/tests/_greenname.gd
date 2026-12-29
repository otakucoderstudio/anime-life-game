# NAME THE GREEN THING. In the stop-point frame a green surface sits where no ray found a collider. This lists every
# mesh instance whose own world AABB contains the point the ray passed through, with its node name, its material and
# its albedo, so the thing is named rather than described.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var pt := Vector3(269.287, 0.772, -104.140)
	print("GREENNAME looking for meshes containing (%.3f, %.3f, %.3f)" % [pt.x, pt.y, pt.z])
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		if not ab.has_point(pt): continue
		var mat := mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null
		var alb := "-"
		var cull := -9
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			alb = str(sm.albedo_color)
			cull = sm.cull_mode
		print("GREENNAME '%s' aabb org (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f)  mat %s albedo %s cull %d" % [
			String(mi.name), ab.position.x, ab.position.y, ab.position.z, ab.size.x, ab.size.y, ab.size.z, str(mat), alb, cull])
		var parent := mi.get_parent()
		print("GREENNAME    parent '%s'  owner '%s'" % [String(parent.name) if parent != null else "-", String(mi.owner.name) if mi.owner != null else "-"])
	quit()
