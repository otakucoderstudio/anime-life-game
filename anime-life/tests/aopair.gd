extends SceneTree
# One camera, two frames, one session: the room with no bake at all and the room with its bake attached.
#
#   ... -s tests/aopair.gd -- --room=et_house_1_int --tag=h1
#   -> /downloads/al_<tag>_ao_before.png  (the room as it renders when the artefact is missing or refused)
#      /downloads/al_<tag>_ao_after.png   (the same camera with the artefact applied)
#
# This is the comparison a bake change has to survive: the same geometry, the same camera, the same session, so the only
# difference between the two frames is the occlusion. The sun in this world is a fixed directional light, so nothing else
# moves between the builds, and the camera is placed from the room's own origin rather than from world coordinates.
var room := "et_house_1_int"
var tag := ""
var world: Node = null

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="): room = a.substr(7)
		elif a.begins_with("--tag="): tag = a.substr(6)
	if tag == "": tag = room.replace("et_house_", "h").replace("_int", "")
	await _shoot(true, "before")
	await _shoot(false, "after")
	quit(0)

func _shoot(disable_bake: bool, name: String) -> void:
	var AO = load("res://world/interior_ao.gd")
	AO.disabled = disable_bake
	if world != null:
		world.queue_free()
		for i in 8: await process_frame
	world = load("res://world/main.tscn").instantiate()
	root.add_child(world)
	for i in 60: await process_frame
	world._fading = true
	world.enter(room, Vector3(0, 0, -40))
	for i in 120: await process_frame
	if world.interior == null:
		print("PAIR %s: the room did not build, no frame" % room); return
	world.player.position = world.interior.global_position + Vector3(0.0, 1.55, 1.6)
	world.player.yaw = 0.0
	world.player.pitch = deg_to_rad(-4.0)
	for i in 10: await physics_frame
	for i in 8: await process_frame
	var path := "/downloads/al_%s_ao_%s.png" % [tag, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("PAIR %s %s: bake %s, saved %s" % [room, name, "off" if disable_bake else "on", path])
	AO.disabled = false
