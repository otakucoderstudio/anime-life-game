extends SceneTree
# Does the shell repaint reach the props? Lists every MeshInstance3D in the cafe after the repaint, with its material and
# whether it still carries a texture, so "the crate and the basket are untouched" is a measured answer.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room = m.interior
	var it = load("res://world/interior_tex.gd").new(); room.add_child(it); it.apply(room)
	var props := 0
	var tex := 0
	for n in room.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var mat: Material = mi.material_override if mi.material_override != null else (mi.get_active_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null)
		var path := "-"
		var has_tex := false
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			path = sm.albedo_texture.resource_path if sm.albedo_texture != null else "no-tex"
			has_tex = sm.albedo_texture != null
		elif mat != null: path = mat.get_class()
		var nm := String(mi.name)
		if nm.to_lower().contains("crate") or nm.to_lower().contains("basket") or nm.to_lower().contains("prop"):
			props += 1
			if has_tex: tex += 1
		print("NODE ", nm, " visible=", mi.is_visible_in_tree(), " mat=", path)
	print("props found=", props, " of them textured=", tex)
	quit()
