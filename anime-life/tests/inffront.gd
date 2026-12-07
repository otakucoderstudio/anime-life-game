extends SceneTree
# The failing informal kits, front wall straight on from inside the room, plus where the finder put the pictures.
var KINDS := ["inf3_a_ochre_two", "inf3_c_pink_tin_two", "inf3_e_cream_three", "inf3_f_grey_unfinished",
	"inf3_h_teal_three", "inf3_i_brick_row_three"]
var m
func _initialize():
	var env := OS.get_environment("IF_KINDS")
	if env != "": KINDS = Array(env.split(","))
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 25: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 80.0; cam.current = true
	for kind in KINDS:
		await m._enter_fade(kind, Vector3(9.72, 0, -15.02))
		for i in 18: await process_frame
		var ins = m.interior
		var spec: Dictionary = m.interior_specs.get(kind, {})
		var hz := float(spec.get("hz", 3.0)); var hx := float(spec.get("hx", 3.0))
		var ip: Vector3 = ins.global_position
		print("\n=== %s front_z=%.2f span=%s holes=%s" % [kind, ins._front_z, str(ins._front_span), str(ins._holes)])
		for n in ins.find_children("DoorView", "MeshInstance3D", true, false):
			var pm: PlaneMesh = n.mesh
			print("   DoorView local=%s world=%s size=%s" % [str(n.position), str(n.global_position - ip), str(pm.size)])
		for n in ins.find_children("DoorShade", "MeshInstance3D", true, false):
			var pm2: PlaneMesh = n.mesh
			print("   DoorShade local=%s world=%s size=%s" % [str(n.position), str(n.global_position - ip), str(pm2.size)])
		cam.global_position = Vector3(ip.x, 1.6, ip.z + hz - 0.45)
		cam.look_at(Vector3(ip.x, 1.2, ip.z - hz), Vector3.UP)
		for i2 in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/if_%s.png" % kind)
		print("SAVED if_%s" % kind)
		# diagnostic: hide the pictures and shoot again. If the doorway shows the same thing, it is the world, not the picture.
		for n in ins.find_children("DoorView", "MeshInstance3D", true, false): n.visible = false
		for i4 in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/if_%s_noDV.png" % kind)
		print("SAVED if_%s_noDV" % kind)
		m.exit_interior()
		for i3 in 6: await process_frame
	quit()
