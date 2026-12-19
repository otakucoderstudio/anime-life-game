# WHAT STRIP OF THE DOOR PHOTOGRAPH DOES EACH WINDOW ACTUALLY SHOW? For every reachable room with a window: read the pane's
# own UV scale and offset, cut exactly that region out of that room's door photograph, and report its brightness and how
# much it varies. A strip with almost no variance is a flat window, whatever the photograph looks like as a whole.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	for k in ["cafe", "bakery", "konbini", "ramen", "pharmacy", "phone", "inf3_b_blue_kiosk", "inf3_d_mint_tin_low", "inf3_g_yellow_tin_shop"]:
		var ret := Vector3(9.6, 0.1, -4.0)
		for d in m.doors:
			if String(d.get("kind", "")) == k and d.has("ret"):
				ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
		await m._enter_fade(k, ret)
		for i: int in 6: await process_frame
		var room = m.interior
		if room == null or room._street_panels.is_empty():
			print("CROP %-22s no room or no pane" % k); m.exit_interior(); continue
		var img: Image = null
		if room.door_tex is Texture2D: img = (room.door_tex as Texture2D).get_image()
		var q := room._street_panels[0] as MeshInstance3D
		var mat := q.material_override as StandardMaterial3D
		var line := ""
		if img != null and mat != null:
			var iw: int = img.get_width(); var ih: int = img.get_height()
			# the material's uv1_scale/offset already encode the crop: scale (sx, sy), offset (ox, oy)
			var sx: float = absf(mat.uv1_scale.x); var sy: float = absf(mat.uv1_scale.y)
			var ox: float = mat.uv1_offset.x; var oy: float = mat.uv1_offset.y
			# the pane is built with scale (sx, -sy) and offset (ox, sy + oy): the sampled v runs from oy to sy + oy,
			# so the offset carries an extra sy that has to come back off before it is used as a row.
			if mat.uv1_scale.x < 0.0: ox = 1.0 - ox - sx
			if mat.uv1_scale.y < 0.0: oy = oy - sy
			var x0: int = clampi(int(ox * iw), 0, iw - 1); var x1: int = clampi(int((ox + sx) * iw), x0 + 1, iw)
			var y0: int = clampi(int(oy * ih), 0, ih - 1); var y1: int = clampi(int((oy + sy) * ih), y0 + 1, ih)
			var strip: Image = img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
			var vals := PackedFloat32Array()
			for y in range(0, strip.get_height(), 2):
				for x in range(0, strip.get_width(), 2):
					vals.append(strip.get_pixel(x, y).v)
			var sum := 0.0
			for v in vals: sum += v
			var mean: float = sum / maxf(vals.size(), 1.0)
			var var2 := 0.0
			for v in vals: var2 += (v - mean) * (v - mean)
			var sd: float = sqrt(var2 / maxf(vals.size(), 1.0))
			line = "photo %dx%d  strip x %d..%d y %d..%d  mean %.3f  sd %.3f" % [iw, ih, x0, x1, y0, y1, mean, sd]
		print("CROP %-22s %s" % [k, line])
		m.exit_interior()
		for i: int in 3: await process_frame
	quit(0)
