extends SceneTree
# THE NESTED ENTRY. school -> school_classroom: the room being left is the picture in the next room's door. Before this the
# classroom's doorway showed the street outside the building, because the photo was only taken when entering from outside.
const OUT := "/tmp/al/scratch_png/"
var m: Node
var pl: CharacterBody3D

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	for c in m.get_children():
		if c is CanvasLayer: c.visible = false
	pl = m.player
	var ret := Vector3(0, 0.1, -20)
	m.enter("school", ret)
	for i in 20: await physics_frame
	if m.interior == null: print("NESTED school did not build"); quit(); return
	print("NESTED school built tex=%s" % ("none" if m._door_tex == null else "set"))
	var org: Vector3 = m.interior.global_position
	pl.teleport(org + Vector3(1.2, 0.4, -4.5))
	pl.yaw = PI
	for i in 10: await physics_frame
	var before: Texture2D = m._door_tex
	m.enter_nested("school_classroom", Vector3(0, 0, -4.5))
	for i in 30: await physics_frame
	print("NESTED inside=%s parent=%s tex_changed=%s size=%s" % [m.inside_kind, m.nested_parent,
		str(m._door_tex != before), "none" if m._door_tex == null else "%dx%d" % [m._door_tex.get_width(), m._door_tex.get_height()]])
	if m.interior == null: quit(); return
	await _shoot("room_X", m.interior.global_position)
	quit()

func _shoot(nm: String, org: Vector3):
	var sp: Dictionary = m.interior_specs[m.inside_kind]
	var hz: float = float(sp.get("hz", 3.0)); var dx: float = float(sp.get("door_x", 0.0))
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 62.0
	await process_frame
	cam.look_at_from_position(org + Vector3(dx, 1.55, 1.2), org + Vector3(dx, 1.20, -hz), Vector3.UP)
	cam.current = true
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OUT + nm + ".png")
	print("SHOT %s saved inside=%s" % [nm, m.inside_kind])
