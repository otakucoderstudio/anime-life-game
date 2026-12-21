# THE BAKE HAS TO MOVE PIXELS. One session, one camera, the bake present and then absent: the same room is entered twice
# and the two frames are compared. A difference of zero is the alarm, not the result - on H1 v21 a bake written to the
# wrong path produced a byte-identical frame and was scored as a pass.
extends SceneTree
const AO := "res://assets/models/easttown/interiors/et_house_4_int.ao"
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _place(m) -> void:
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	# AT THE TOP OF H2'S STAIRS, looking down the upper flight the way a person standing there would: the landing and
	# the lower flight are below and ahead, the level-1 floor is at the feet. yaw 0 faces -z, which is down lfB.
	# inside H4, standing in the far corner looking across the one room it has: floor 0.2600, extent x -2.8444..2.8444,
	# z -2.2668..3.3146, eye at 1.9 m so the floor, the walls and the ceiling line are all in frame.
	p.teleport(org + Vector3(-2.20, 1.90, -1.60))
	p.yaw = atan2(-1.0, -1.0)
	if p.get("pitch") != null: p.set("pitch", -0.12)
	for i: int in 12: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_4_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/h4_baked.png")
	print("H4BAKE baked frame shot")
	m.exit_interior()
	for i: int in 20: await process_frame
	# the bake goes away for the second entry, in the same session
	var abs_ao := ProjectSettings.globalize_path(AO)
	var dir := DirAccess.open(ProjectSettings.globalize_path("res://assets/models/easttown/interiors/"))
	if dir != null and DirAccess.dir_exists_absolute(abs_ao):
		dir.rename("et_house_4_int.ao", "et_house_4_int.ao.off")
		print("H4BAKE bake moved aside: %s" % str(DirAccess.dir_exists_absolute(abs_ao + ".off")))
	else:
		print("H4BAKE bake directory not found at %s" % abs_ao)
	m.enter("et_house_4_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/h4_unbaked.png")
	print("H4BAKE unbaked frame shot")
	quit(0)
