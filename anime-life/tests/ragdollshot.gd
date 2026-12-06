extends SceneTree
# One before/after pair of the same resident in the same room, same camera: standing, then knocked and settled.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/ragdollshot.gd
var m
var ch

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 12: await process_frame
	var room: Node3D = m.interior
	var org: Vector3 = room.global_position
	ch = load("res://actors/character.gd").new()
	room.add_child(ch)
	if not ch.setup(1.0, "res_shopworker"):
		print("NO BODY"); quit(); return
	ch.global_position = org + Vector3(-0.6, 0.0, 0.2)
	ch.rotation.y = PI
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); cam.fov = 55.0; room.add_child(cam)
	cam.current = true
	cam.global_position = ch.global_position + Vector3(0.35, 1.5, 1.95)
	cam.look_at(ch.global_position + Vector3(0, 0.55, 0), Vector3.UP)
	for i in 10: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://ragdoll_before.png")

	var rd = load("res://world/ragdoll.gd").new()
	ch.add_child(rd)
	var ok: bool = rd.build(ch)
	print("built=", ok, " bodies=", rd.body_count())
	if not ok: quit(); return
	rd.knock(Vector3(0, 0, -1), 2.6)
	for i in 150: await physics_frame
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://ragdoll_after.png")
	print("done running=", rd.running, " cam=", cam.global_position, " ch=", ch.global_position)
	quit()
