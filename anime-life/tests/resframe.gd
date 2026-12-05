extends SceneTree
# One frame of the street with the five residents walking, from the same fixed camera every lighting shot in this pass
# used: the player at (0, 0, -70) and a camera 3 m behind him looking straight down the street. The pedestrians are
# placed by hand and their walk clips are seeked to different phases, because a still has to show them mid-stride and
# five bodies started at the same instant would move in lockstep.
# AL_TAG  file prefix (default hero)
# AL_HOUR light hour (default 17.5)
var m
func _initialize():
	var tag: String = OS.get_environment("AL_TAG") if OS.get_environment("AL_TAG") != "" else "hero"
	if OS.get_environment("AL_HOUR") == "": OS.set_environment("AL_HOUR", "17.5")
	DisplayServer.window_set_size(Vector2i(1600, 900))
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 14: await process_frame
	var dn = m.get_node("DayNight")
	for i in 6: await process_frame
	dn.set_process(false)
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	# five of them: the "many" pick, one body per path
	var q = root.get_node("Quality")
	q.people_pick(3)
	for i in 12: await process_frame
	var ped = m.get_node("Pedestrians")
	var auto: bool = OS.get_environment("AL_AUTO") == "1"
	if not auto: ped.set_physics_process(false)
	# [x, z, heading degrees, clip phase 0..1] - heading 0 walks away from the camera, 180 walks toward it
	var place := [
		[-7.3, -73.5, 180.0, 0.42],
		[7.4, -75.5, 180.0, 0.62],
		[-7.8, -79.0, 180.0, 0.30],
		[8.0, -84.0, 180.0, 0.55],
		[-7.6, -92.0, 180.0, 0.75],
	]
	print("RF %s peds=%d hour=%.2f" % [tag, ped.peds.size(), dn.hour])
	for i in (mini(ped.peds.size(), place.size()) if not auto else 0):
		var p: Dictionary = ped.peds[i]
		var ch: Node3D = p.node
		var pl: Array = place[i]
		ch.global_position = Vector3(float(pl[0]), ped.PAVEMENT_Y, float(pl[1]))
		ch.rotation.y = deg_to_rad(float(pl[2]))
		var ap: AnimationPlayer = ch.ap
		ap.play("walk")
		ap.speed_scale = 1.0
		ap.seek(ap.get_animation("walk").length * float(pl[3]), true)
		print("RF %s body%d model=%s at=(%.1f,%.1f) yaw=%.0f phase=%.2f" % [tag, i, str(ped.MODELS[i % ped.MODELS.size()]), float(pl[0]), float(pl[1]), float(pl[2]), float(pl[3])])
	if auto:
		for i in 150: await process_frame
		for i in ped.peds.size():
			var c2: Node3D = ped.peds[i].node
			print("RF %s auto%d at=(%.1f,%.1f) yaw=%.0f vis=%s" % [tag, i, c2.global_position.x, c2.global_position.z, rad_to_deg(c2.rotation.y), str(c2.visible)])
	m.player.set_third_person(true); m.player.set_physics_process(false); m.player.set_process(false)
	m.player.pitch = 0.0
	m.player.teleport(Vector3(0, 0, -70)); m.player.yaw = 0.0; m.player.body.rotation.y = 0.0
	for i in 10: await process_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	var pivot: Vector3 = m.player.global_position + Vector3(0, m.player.TP_HEAD, 0)
	cam.global_position = pivot + Vector3(m.player.TP_SHOULDER, 0.0, 3.0)
	cam.global_rotation = Vector3(0, 0, 0)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/rf_%s.png" % tag)
	print("RF %s shot" % tag)
	quit()
