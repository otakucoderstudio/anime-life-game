# IS THERE ANYBODY IN THE PICTURE? The player's own camera, default settings (no tier, no people forced), an hour of
# choice, and a count of pedestrian bodies inside that camera's frustum - the thing a distance proxy cannot answer.
#   xvfb-run -a godot --path . -s tests/_inframe.gd        (AL_HOUR, AL_WAIT in frames, AL_SHOT=<path>)
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	var wait: int = int(OS.get_environment("AL_WAIT")) if OS.get_environment("AL_WAIT") != "" else 120
	for i: int in wait: await process_frame
	var h: float = float(OS.get_environment("AL_HOUR")) if OS.get_environment("AL_HOUR") != "" else 10.0
	m.daynight.hour = h
	m.player.teleport(Vector3(8.6, 0.2, -4.0))
	for i: int in 30:
		m.daynight.hour = h
		await process_frame
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	if cam == null: print("INFRAME no camera"); quit(1); return
	var ped = m.get_node_or_null("Pedestrians")
	var bodies := 0; var walk := 0; var in_frustum := 0; var listed := ""
	if ped != null:
		bodies = ped.peds.size()
		for b in ped.peds:
			if bool(b.get("inside", false)): continue
			walk += 1
			var pos: Vector3 = b.node.global_position
			var ok: bool = cam.is_position_in_frustum(pos) and pos.distance_to(cam.global_position) < cam.far
			if ok: in_frustum += 1
			listed += "%d@%.0fm%s " % [int(b.slot), pos.distance_to(cam.global_position), "*" if ok else ""]
	# ONE FACING IS NOT THE QUESTION: a player turns round. Sweep the player through eight headings and report the best.
	var best := in_frustum
	var per := ""
	for k in range(8):
		m.player.yaw = float(k) * PI / 4.0
		for i: int in 6: await process_frame
		var c2: Camera3D = root.get_viewport().get_camera_3d()
		var n2 := 0
		for b in ped.peds:
			if bool(b.get("inside", false)): continue
			if c2.is_position_in_frustum(b.node.global_position): n2 += 1
		per += "%d " % n2
		best = maxi(best, n2)
	print("INFRAME hour=%.1f cam=%s bodies=%d walking=%d IN_FRUSTUM=%d BEST_OVER_8_YAWS=%d per_yaw=%s" % [h, str(cam.global_position.round()), bodies, walk, in_frustum, best, per])
	print("INFRAME slots %s" % listed)
	# THE HOURS, not just one: if mid-morning is thin and noon is fine, that is a schedule answer, not a routing one.
	if OS.get_environment("AL_HOURS") != "":
		for hs in String(OS.get_environment("AL_HOURS")).split(","):
			var hh: float = float(hs)
			m.daynight.hour = hh
			for i: int in 20:
				m.daynight.hour = hh
				await process_frame
			var c3: Camera3D = root.get_viewport().get_camera_3d()
			var w3 := 0; var in3 := 0; var best3 := 0
			for b in ped.peds:
				if bool(b.get("inside", false)): continue
				w3 += 1
				if c3.is_position_in_frustum(b.node.global_position): in3 += 1
			for k in range(8):
				m.player.yaw = float(k) * PI / 4.0
				for i: int in 4: await process_frame
				var c4: Camera3D = root.get_viewport().get_camera_3d()
				var n4 := 0
				for b in ped.peds:
					if bool(b.get("inside", false)): continue
					if c4.is_position_in_frustum(b.node.global_position): n4 += 1
				best3 = maxi(best3, n4)
			print("INFRAME hour=%.0f bodies=%d walking=%d spawn_facing=%d best8=%d" % [hh, ped.peds.size(), w3, in3, best3])
	await RenderingServer.frame_post_draw
	var shot: String = OS.get_environment("AL_SHOT") if OS.get_environment("AL_SHOT") != "" else "/downloads/inframe.png"
	var img: Image = root.get_viewport().get_texture().get_image()
	print("INFRAME saved err=%d %s" % [img.save_png(shot), shot])
	quit(0)
