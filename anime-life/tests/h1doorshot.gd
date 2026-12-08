extends SceneTree
# H1's door seen from inside, from angles that graze the reveal: if any of our wall edge shows through her lining, it
# shows here. Room space throughout: the room origin is added once, at the end.
#   /downloads/al_h1door_<left|right>.png
const ROOM := "et_house_1_int"
const FRONT_INNER := -2.267   # the shell's front wall, inner face

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter(ROOM, Vector3(0, 0, -40))
	for i in 90: await process_frame
	if m.interior == null: print("H1 room did not build"); quit(1); return
	var org: Vector3 = m.interior.global_position
	var cam := Camera3D.new()
	cam.fov = 72.0
	root.add_child(cam)
	cam.current = true
	var target := Vector3(1.4810, 1.2500, FRONT_INNER)          # the door's own centre, in room space
	for probe in [["left", Vector3(2.75, 1.42, FRONT_INNER + 1.05)], ["right", Vector3(0.28, 1.42, FRONT_INNER + 1.05)]]:
		var p: Vector3 = probe[1]
		cam.global_position = org + p
		cam.look_at(org + target, Vector3.UP)
		for i in 10: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_h1door_%s.png" % String(probe[0]))
		print("H1 shot %s: camera room %s looking at %s" % [String(probe[0]), str(p), str(target)])
	quit()
