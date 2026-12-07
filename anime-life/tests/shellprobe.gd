extends SceneTree
# THE SHELL INSTALLER AGAINST A STAND-IN. No shell GLB exists yet, so this puts the installer on a synthetic street of twelve
# blocks, one per height class in turn, and prints what it decided for each: shell, palette, layout, the asset it will ask for,
# and the door trigger it hands to the game. Then it shoots the street so the stand-ins can be looked at.
# The point is that the day Hotaru's first GLB lands at res://assets/models/shells/<shell>_<layout>.glb the same code instantiates
# it with no change here: the only difference is stand_in going false.
var m
func _initialize():
	var street := Node3D.new(); street.name = "Street"; root.add_child(street)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(90, 24)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.56, 0.55); gm.roughness = 1.0
	ground.material_override = gm; street.add_child(ground)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
	sun.light_energy = 1.1; street.add_child(sun)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.88)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.82)
	e.ambient_light_energy = 0.9
	env.environment = e; street.add_child(env)
	# twelve blocks: 6 m wide, 12 m deep, walking the five classes so every band and the neighbour rule are exercised
	var lots: Array = []
	var classes := [11.0, 14.0, 17.0, 20.0, 23.0]
	for i in 12:
		var h: float = classes[i % 5]
		lots.append({"id": "synth_%02d" % i, "kind": "generated", "cx": -33.0 + i * 6.0, "cz": 0.0,
			"x0": -36.0 + i * 6.0, "x1": -30.0 + i * 6.0, "z0": -6.0, "z1": 6.0,
			"size_x": 6.0, "size_z": 12.0, "yaw": 0, "height": h})
	var inst = load("res://world/shells.gd").new()
	inst.name = "ShellInstaller"; street.add_child(inst)
	inst.plan_lots(lots)
	for e2 in inst.plan: inst.place(street, e2)
	print("SHELLPROBE plan=%d installed=%d stand_in=%d" % [inst.plan.size(), inst.installed, inst.stand_ins])
	for e3 in inst.plan:
		var dr: Dictionary = inst.door_for(e3)
		print("  %s h=%.0f shell=%s pal=%d layout=%s stand_in=%s door=(%.2f,%.2f) ret=(%.2f,%.2f)" % [
			String(e3.l.id), float(e3.l.height), e3.shell, e3.palette, e3.layout, e3.stand_in,
			dr.p[0], dr.p[2], dr.ret[0], dr.ret[2]])
	# neighbour rule: no two adjacent blocks may share shell AND palette
	var bad := 0
	for i in range(1, inst.plan.size()):
		var a = inst.plan[i - 1]; var b = inst.plan[i]
		if String(a.shell) == String(b.shell) and int(a.palette) == int(b.palette): bad += 1
	print("SHELLPROBE adjacent clashes=%d (must be 0)" % bad)
	var specs := {}
	for e4 in inst.plan: specs[String(e4.layout)] = inst.spec_for(e4)
	for k in specs: print("  SPEC %s hx=%.1f hz=%.1f door_x=%.1f" % [k, specs[k].hx, specs[k].hz, specs[k].door_x])
	var cam := Camera3D.new(); cam.fov = 42.0; cam.position = Vector3(-2.0, 16.0, 62.0)
	cam.look_at(Vector3(-2.0, 7.0, 0.0)); street.add_child(cam); cam.current = true
	for i2 in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/shells_street.png")
	print("SHELLPROBE frame written")
	quit()
