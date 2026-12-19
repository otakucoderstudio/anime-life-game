# EVERY ROOM, ITS WINDOWS AND WHAT ITS SURFACES ARE MADE OF. Answers: how many rooms have windows, how many can already
# shut them, and where the palette pass (the thing the 0.85 and the glow split depend on) is not in play.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var kinds: Array = []
	for k in m.interior_specs.keys(): kinds.append(String(k))
	kinds.sort()
	print("SURVEY rooms=%d: %s" % [kinds.size(), ", ".join(kinds)])
	var only := OS.get_environment("AL_SURVEY_ONLY")
	if only != "":
		var keep: Array = []
		for k in only.split(","): if kinds.has(k): keep.append(k)
		kinds = keep
	for k in kinds:
		m.enter(k, Vector3(9.6, 0.1, -4.0))
		for i: int in 5: await process_frame
		var room = m.interior
		if room == null:
			print("SURVEY %-16s NO ROOM" % k); continue
		var holes: int = room._holes.size()
		var win := 0
		for h in room._holes:
			if absf((float(h[0]) + float(h[1])) * 0.5 - float(room.door_x)) > 1.0: win += 1
		var vcol := 0; var emis := 0; var std := 0; var shader := 0; var other := 0
		for n in room.find_children("*", "MeshInstance3D", true, false):
			var g := n as MeshInstance3D
			var mat: Material = g.material_override
			if mat == null and g.mesh != null and g.mesh.get_surface_count() > 0: mat = g.mesh.surface_get_material(0)
			if mat is StandardMaterial3D:
				std += 1
				var s := mat as StandardMaterial3D
				if s.vertex_color_use_as_albedo: vcol += 1
				if s.emission_enabled and s.emission_energy_multiplier > 0.001: emis += 1
			elif mat is ShaderMaterial: shader += 1
			elif mat == null: other += 1
		print("SURVEY %-16s holes=%d windows=%d panels=%d palette=%s glow=%s lamps=%d shadeable=%d vcol=%d emissive=%d shader=%d null=%d shut_ok=%s" % [
			k, holes, win, room._street_panels.size(),
			str(room.get_node_or_null("TexPalette") != null), str(room.get_node_or_null("TexGlow") != null),
			room.room_lights.size(), std, vcol, emis, shader, other, str(room.has_method("set_windows_shut"))])
		m.exit_interior()
		for i: int in 3: await process_frame
	quit(0)
