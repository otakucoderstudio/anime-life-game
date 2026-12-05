extends SceneTree
# Feet contact at the camera distance the player actually uses. Bias from the environment so each setting gets a
# fresh scene: changing bias mid-run left the later shots with no shadow at all, which is its own bug to look at.
var m
var sun
var cam: Camera3D
func _initialize():
	var bias := float(OS.get_environment("AL_BIAS")) if OS.get_environment("AL_BIAS") != "" else 0.12
	var nbias := float(OS.get_environment("AL_NBIAS")) if OS.get_environment("AL_NBIAS") != "" else 1.6
	var blur := float(OS.get_environment("AL_BLUR")) if OS.get_environment("AL_BLUR") != "" else 1.0
	var y := float(OS.get_environment("AL_Y")) if OS.get_environment("AL_Y") != "" else 0.0
	var tag := OS.get_environment("AL_TAG")
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	sun = m.sun
	sun.shadow_bias = bias; sun.shadow_normal_bias = nbias; sun.shadow_blur = blur
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	m.player.set_third_person(true); m.player.set_physics_process(false); m.player.set_process(false)
	m.player.teleport(Vector3(0, y, -70)); m.player.yaw = 0.0; m.player.pitch = 0.0
	m.player.body.rotation.y = 0.0
	for i in 12: await process_frame
	cam = Camera3D.new(); root.add_child(cam); cam.current = true
	var p: Vector3 = m.player.global_position
	cam.global_position = p + Vector3(0.25, 0.75, 2.857)
	cam.look_at(p + Vector3(0.0, 0.12, 0.0), Vector3.UP)
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/fc_%s.png" % tag)
	print("FC %s bias=%.2f nbias=%.2f blur=%.1f y=%.2f" % [tag, bias, nbias, blur, y])
	quit()
