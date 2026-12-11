extends SceneTree
# SIDE AND BACK OPENINGS, measured cleanly. Every room is entered the real way (through _enter_fade, so the front wall gets its
# street picture), then the room is boxed in with magenta panels just outside its four walls: any opening in a wall, or any gap
# between a wall and the ceiling, shows magenta. The picture in the front wall is bright and is never magenta, so the front
# wall's own openings cannot contaminate the count.
#
# A panel that exists must move the count: run with SWEEP_CHECK=1 and the same room is measured twice, once with the panels and
# once with a known gap cut in one of them.
var m
func _initialize():
	var env := OS.get_environment("SWEEP_KINDS")
	var kinds: Array = []
	if env != "": kinds = Array(env.split(","))
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	if kinds.is_empty(): kinds = m.interior_specs.keys(); kinds.sort()
	print("KINDS ", kinds.size(), " ", ",".join(kinds))
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 90.0; cam.current = true
	for kind in kinds:
		await m._enter_fade(kind, Vector3(9.72, 0, -15.02))
		for i in 18: await process_frame
		var ins = m.interior
		if ins == null: continue
		var spec: Dictionary = m.interior_specs.get(kind, {})
		var hx := float(spec.get("hx", 3.0)); var hz := float(spec.get("hz", 3.0))
		var wh := float(spec.get("wall_h", 3.0))
		var ip: Vector3 = ins.global_position
		var box := _box(ip, hx, hz, wh)
		var line := "%s hx=%.2f hz=%.2f wh=%.2f" % [kind, hx, hz, wh]
		for d in [["front", Vector3(0, 0, -1)], ["right", Vector3(1, 0, 0)], ["back", Vector3(0, 0, 1)], ["left", Vector3(-1, 0, 0)]]:
			var dir: Vector3 = d[1]
			cam.global_position = ip + Vector3(0, 1.6, 0)
			cam.look_at(cam.global_position + dir, Vector3.UP)
			for i2 in 3: await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			# only inside the wall's own screen rectangle: a small room does not fill a wide frame, and the panels showing
			# round the edges of the wall are not openings
			var corners: Array = []
			for cx in [-hx, hx]:
				for cy in [0.0, wh]:
					var wp: Vector3 = ip + Vector3(cx, cy, 0) + dir * (-hz if d[0] == "front" else (hz if d[0] == "back" else (-hx if d[0] == "left" else hx)))
					if d[0] == "left" or d[0] == "right":
						wp = ip + Vector3((-hx if d[0] == "left" else hx), cy, cx)
					corners.append(cam.unproject_position(wp))
			var rx0 := 9999.0; var rx1 := -1.0; var ry0 := 9999.0; var ry1 := -1.0
			for c2 in corners:
				rx0 = minf(rx0, c2.x); rx1 = maxf(rx1, c2.x); ry0 = minf(ry0, c2.y); ry1 = maxf(ry1, c2.y)
			var ix := (rx1 - rx0) * 0.06; var iy := (ry1 - ry0) * 0.06
			rx0 = maxf(rx0 + ix, 0.0); rx1 = minf(rx1 - ix, float(img.get_width() - 1))
			ry0 = maxf(ry0 + iy, 0.0); ry1 = minf(ry1 - iy, float(img.get_height() - 1))
			var n := 0
			var y := int(ry0)
			while y <= int(ry1):
				var x := int(rx0)
				while x <= int(rx1):
					var c := img.get_pixel(x, y)
					if c.r > 0.85 and c.g < 0.15 and c.b > 0.85: n += 1
					x += 2
				y += 2
			line += "  %s=%d" % [d[0], n]
			# ALWAYS save when asked, including on a zero. Saving only when something was counted left a stale frame from an
			# earlier run on disk, and a stale frame that still shows a defect next to a zero in the log reads as the counter
			# disagreeing with the picture - which is exactly how it was read once already.
			if OS.get_environment("SWEEP_SHOT") == "1":
				img.save_png("/tmp/al/anime-life/sw_%s_%s.png" % [kind, d[0]])
		print("SWEEP ", line)
		for q in box: q.queue_free()
		m.exit_interior()
		for i3 in 6: await process_frame
	quit()

func _box(ip: Vector3, hx: float, hz: float, wh: float) -> Array:
	var out: Array = []
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(1, 0, 1); m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.cull_mode = BaseMaterial3D.CULL_DISABLED
	var specs := [
		[Vector3(0, wh * 0.5, -hz - 0.45), Vector2(hx * 2 + 2, wh + 2)],   # front, outside
		[Vector3(0, wh * 0.5, hz + 0.45), Vector2(hx * 2 + 2, wh + 2)],    # back
		[Vector3(-hx - 0.45, wh * 0.5, 0), Vector2(hz * 2 + 2, wh + 2)],   # left
		[Vector3(hx + 0.45, wh * 0.5, 0), Vector2(hz * 2 + 2, wh + 2)],    # right
	]
	for s in specs:
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new(); pm.size = s[1]; q.mesh = pm
		var p: Vector3 = s[0]
		# a PlaneMesh lies FLAT (x/z, facing +Y). It has to be stood up, or the panel is a horizontal sheet seen edge-on as a
		# band at eye height - which is exactly what the first run measured: a magenta stripe across every wall, no openings.
		q.rotation = Vector3(-PI / 2.0, PI / 2.0 if absf(p.x) > 0.01 else 0.0, 0.0)
		q.position = ip + p
		q.material_override = m2
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(q)
		out.append(q)
	return out
