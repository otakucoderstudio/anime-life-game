extends SceneTree
# One resident body walking at a fixed camera, so a garment the legs can cut through is visible rather than inferred.
# AL_WHO  body id from character.gd's RESIDENTS (default res_olderwoman)
# AL_TAG  file prefix
# AL_N    phases to render across one walk cycle (default 6); each phase is rendered front and side
# AL_HOUR light hour (default 9)
# AL_DIST camera distance in metres (default 3.0)
# AL_ROT  body yaw in degrees, so a camera can look at her front (180) or her back (0)
# The pose comes from AnimationPlayer.seek(t), not from stepping physics, so a phase is the same on every run.
var m
func _initialize():
	var who: String = OS.get_environment("AL_WHO") if OS.get_environment("AL_WHO") != "" else "res_olderwoman"
	var tag: String = OS.get_environment("AL_TAG") if OS.get_environment("AL_TAG") != "" else "walk"
	var n: int = int(OS.get_environment("AL_N")) if OS.get_environment("AL_N") != "" else 6
	var dist: float = float(OS.get_environment("AL_DIST")) if OS.get_environment("AL_DIST") != "" else 3.0
	if OS.get_environment("AL_HOUR") != "": OS.set_environment("AL_HOUR", OS.get_environment("AL_HOUR"))
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 14: await process_frame
	var dn = m.get_node("DayNight")
	for i in 6: await process_frame
	dn.set_process(false)
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	var body: Node3D = load("res://actors/character.gd").new()
	m.add_child(body)
	if not body.setup(1.0, who):
		print("RW %s SETUP FAIL" % tag); quit(); return
	var at := Vector3(0, 0, -70)
	body.global_position = at
	body.rotation.y = deg_to_rad(float(OS.get_environment("AL_ROT"))) if OS.get_environment("AL_ROT") != "" else 0.0
	var ca := Camera3D.new(); m.add_child(ca); ca.fov = 45.0
	var cb := Camera3D.new(); m.add_child(cb); cb.fov = 45.0
	var aim: Vector3 = at + Vector3(0, 0.95, 0)
	ca.global_position = at + Vector3(0, 1.05, dist); ca.look_at(aim, Vector3.UP)
	cb.global_position = at + Vector3(dist, 1.05, 0); cb.look_at(aim, Vector3.UP)
	var ap: AnimationPlayer = body.ap
	ap.play("walk")
	ap.speed_scale = 1.0
	var cyc: float = ap.get_animation("walk").length
	print("RW %s who=%s cycle=%.3f dist=%.2f hour=%.2f" % [tag, who, cyc, dist, dn.hour])
	for i in n:
		var t: float = cyc * float(i) / float(n)
		ap.seek(t, true)
		await process_frame
		await process_frame
		ca.current = true
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/rw_%s_%d_f.png" % [tag, i])
		cb.current = true
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/rw_%s_%d_s.png" % [tag, i])
		print("RW %s phase %d t=%.3f" % [tag, i, t])
	quit()
