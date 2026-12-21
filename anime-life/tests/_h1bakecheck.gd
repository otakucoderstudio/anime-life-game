# THE BAKE HAS TO MOVE PIXELS. One session, one camera, the bake present and then absent: the same room is entered twice
# and the two frames are compared. A difference of zero is the alarm, not the result - on H1 v21 a bake written to the
# wrong path produced a byte-identical frame and was scored as a pass.
extends SceneTree
const AO := "res://assets/models/easttown/interiors/et_house_1_int.ao"
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _place(m) -> void:
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	p.teleport(org + Vector3(-2.45, 3.40, 1.70))
	p.yaw = atan2(-1.0, 0.0)
	for i: int in 12: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/h1_baked.png")
	print("H1BAKE baked frame shot")
	m.exit_interior()
	for i: int in 20: await process_frame
	# the bake goes away for the second entry, in the same session
	var abs_ao := ProjectSettings.globalize_path(AO)
	var dir := DirAccess.open(ProjectSettings.globalize_path("res://assets/models/easttown/interiors/"))
	if dir != null and DirAccess.dir_exists_absolute(abs_ao):
		dir.rename("et_house_1_int.ao", "et_house_1_int.ao.off")
		print("H1BAKE bake moved aside: %s" % str(DirAccess.dir_exists_absolute(abs_ao + ".off")))
	else:
		print("H1BAKE bake directory not found at %s" % abs_ao)
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/h1_unbaked.png")
	print("H1BAKE unbaked frame shot")
	quit(0)
