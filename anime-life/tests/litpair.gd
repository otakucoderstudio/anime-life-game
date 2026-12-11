extends SceneTree
# The cafe's first lighting pass: before (one omni at 0.75) and after (ambient omni plus a warm light over the counter),
# same camera, so the change can be judged rather than described.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/litpair.gd
const CAMS := [
	["across", Vector3(1.2, 1.43, -1.6), Vector3(-1.4, 0.9, 2.0)],
	["counter", Vector3(-1.0, 1.43, -0.6), Vector3(-1.0, 1.00, 2.0)],
]
var m
var org: Vector3
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room = m.interior
	org = room.global_position
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); cam.fov = 60.0; room.add_child(cam); cam.current = true
	var cl = room.get_node_or_null("CounterLight")
	# BEFORE: the room as it was, one omni at 0.75 doing all of it, no counter light. AFTER: the same room with the omni
	# dropped to ambient duty and the warm counter light on. Same process, same camera, only the lights differ.
	var main_omni: OmniLight3D = null
	for n in room.get_children():
		if n is OmniLight3D and n != cl: main_omni = n
	if cl != null and main_omni != null:
		var cl_e: float = cl.light_energy
		cl.visible = false; main_omni.light_energy = 0.75
		for c in CAMS:
			await _shot(cam, c[1], c[2], "res://lit_before_" + c[0] + ".png")
		cl.visible = true; cl.light_energy = cl_e; main_omni.light_energy = 0.22
		for c in CAMS:
			await _shot(cam, c[1], c[2], "res://lit_after_" + c[0] + ".png")
	print("counter light=", cl != null, " energy=", cl.light_energy if cl != null else 0.0, " range=", cl.omni_range if cl != null else 0.0,
		" pos=", cl.position if cl != null else Vector3.ZERO)
	print("done")
	quit()
func _shot(cam: Camera3D, pos: Vector3, at: Vector3, path: String):
	cam.global_position = org + pos
	cam.look_at(org + at, Vector3.UP)
	for k in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
