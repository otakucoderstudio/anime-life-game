# THE BAKE HAS TO MOVE PIXELS. One session, one camera, the bake present and then absent: the same room is entered twice
# and the two frames are compared. A difference of zero is the alarm, not the result - on H1 v21 a bake written to the
# wrong path produced a byte-identical frame and was scored as a pass.
extends SceneTree
const AO := "res://assets/models/easttown/interiors/et_house_2_int.ao"
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _place(m) -> void:
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	# AT THE TOP OF H2'S STAIRS, looking down the upper flight the way a person standing there would: the landing and
	# the lower flight are below and ahead, the level-1 floor is at the feet. yaw 0 faces -z, which is down lfB.
	p.teleport(org + Vector3(2.19, 3.38, 2.05))
	p.yaw = 0.0
	if p.get("pitch") != null: p.set("pitch", -0.22)
	for i: int in 12: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_2_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/h2_baked.png")
	print("H2BAKE baked frame shot")
	m.exit_interior()
	for i: int in 20: await process_frame
	# the bake goes away for the second entry, in the same session
	var abs_ao := ProjectSettings.globalize_path(AO)
	var dir := DirAccess.open(ProjectSettings.globalize_path("res://assets/models/easttown/interiors/"))
	if dir != null and DirAccess.dir_exists_absolute(abs_ao):
		dir.rename("et_house_2_int.ao", "et_house_2_int.ao.off")
		print("H2BAKE bake moved aside: %s" % str(DirAccess.dir_exists_absolute(abs_ao + ".off")))
	else:
		print("H2BAKE bake directory not found at %s" % abs_ao)
	m.enter("et_house_2_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/h2_unbaked.png")
	print("H2BAKE unbaked frame shot")
	quit(0)
