# IS THE BRIGHT STRIP THE KEY OR THE BAKE? The composed shader attenuates ONLY the fill with COLOR.a: the key term
# (key_color * key_energy * ndl * well_mask) is untouched by the bake, so a surface the key reaches through the well
# opening is bright no matter how occluded it is. That is a different thing from a vertex written unoccluded at 1.0, and
# the two are told apart by switching each off in one session at one camera:
#   0 as shipped
#   1 key_energy 0        - if the strip goes, the strip is the key
#   2 ao_force 1.0        - if the strip stays with the bake neutralised, the bake never made it
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _place(m) -> void:
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	p.teleport(org + Vector3(2.19, 3.38, 2.05))
	p.yaw = 0.0
	if p.get("pitch") != null: p.set("pitch", -0.22)
	for i: int in 12: await process_frame
func _mats(m) -> Array:
	var out := []
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for slot in [m3.material_override, m3.get_surface_override_material(0)]:
			if slot is ShaderMaterial:
				var sm := slot as ShaderMaterial
				if sm.shader != null and String(sm.shader.resource_path).contains("interior_ao"):
					out.append(sm)
	return out
func _apply(m, k: String, v: float) -> int:
	var n := 0
	for sm in _mats(m):
		sm.set_shader_parameter(k, v); n += 1
	return n
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_2_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	print("KEY composed materials found: %d" % _mats(m).size())
	await _shot("/tmp/key_0.png")
	print("KEY 0 as shipped")
	print("KEY set key_energy 0 on %d materials" % _apply(m, "key_energy", 0.0))
	await _shot("/tmp/key_1.png")
	print("KEY 1 key_energy 0")
	print("KEY key back on %d, ao_force 1.0 on %d" % [_apply(m, "key_energy", 3.2), _apply(m, "ao_force", 1.0)])
	await _shot("/tmp/key_2.png")
	print("KEY 2 ao_force 1.0 (bake neutralised)")
	print("KEY ao_force back to -1 on %d" % _apply(m, "ao_force", -1.0))
	# 3. the well mask made uniform. If the strip goes here it is the mask's own edge, i.e. the boundary of the patch the
	# key throws through the opening; if it stays, the key is landing on those fragments whatever the mask says.
	print("KEY well_soft 100.0 on %d" % _apply(m, "well_soft", 100.0))
	await _shot("/tmp/key_3.png")
	print("KEY 3 well_soft 100.0 (mask uniform)")
	quit(0)
