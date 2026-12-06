extends SceneTree
# THE GATE for PR 457, with a measured noise floor. The question is whether the scoped indoor ambient leaks outdoors.
# A single before/after pair cannot answer it, because the street is not static: residents walk, vehicles move and the
# phone HUD shows a clock, so two frames a second apart differ for reasons that have nothing to do with the patch.
#
# So this shoots THREE frames from one camera with the day/night driver frozen and the touch HUD hidden:
#   1. before          the street as it is
#   2. control         after the same number of frames the enter-and-leave costs, WITHOUT entering anything
#   3. after           after entering the cafe and leaving again
# before-vs-control is the noise floor. If before-vs-after is the same size, the patch leaks nothing; if it is bigger,
# or if the mean brightness moves, it does.
var m
var cam: Camera3D
var dn
var q
const HOUR := 13.0
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	q = root.get_node("Quality")
	q.perf_overlay = false
	print("tier=", q.tier, " pinned=", q.pinned, " render_h=", int(q.cfg().render_h))
	dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false)
	dn.hour = HOUR; dn.apply()
	var tch = m.get_node_or_null("Touch")
	if tch != null: tch.visible = false
	var pp: Vector3 = m.player.global_position
	cam = Camera3D.new(); m.add_child(cam); cam.fov = 65.0; cam.current = true
	cam.global_position = pp + Vector3(0, 1.55, 0); cam.look_at(pp + Vector3(5.0, 1.1, 7.0), Vector3.UP)
	await _shot("res://gate_before.png")
	print("before  amb=", m.env.ambient_light_color, " e=", m.env.ambient_light_energy, " sun=", m.sun.light_energy)
	# control: the same elapsed frames as the enter-and-leave below, with nothing entered
	for i in 130: await process_frame
	await _shot("res://gate_control.png")
	print("control amb=", m.env.ambient_light_color, " e=", m.env.ambient_light_energy, " sun=", m.sun.light_energy)
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	print("inside  amb=", m.env.ambient_light_color, " e=", m.env.ambient_light_energy)
	m._leave_fade()
	for i in 90:
		await process_frame
		if not m._fading and String(m.inside_kind) == "": break
	dn.apply()                      # what normal play does outdoors every frame
	for i in 8: await process_frame
	await _shot("res://gate_after.png")
	print("after   amb=", m.env.ambient_light_color, " e=", m.env.ambient_light_energy, " sun=", m.sun.light_energy)
	print("tier now=", q.tier, " pinned=", q.pinned, " size=", root.get_viewport().get_texture().get_image().get_size())
	print("done")
	quit()
func _shot(path: String):
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
