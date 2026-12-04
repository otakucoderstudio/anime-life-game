extends SceneTree
# Grab without permission and drag to move (Marwan, 7:24): press on another player, a ring shows on his face, drag and
# his body follows the finger, let go and he stays there.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var net = root.find_child("NetPlay", true, false)
	var grb = root.find_child("Grab", true, false)
	var p = m.player
	var cam: Camera3D = p.cam
	# no real peer: on + host role is enough, and _process skips its peer cleanup while peer is null
	net.on = true; net.role = "host"
	for i in 4: await physics_frame
	# a second player standing three metres in front of us
	net._spawn(2)
	for i in 4: await physics_frame
	var a: Node3D = net.avatars[2]
	var at: Vector3 = p.global_position + Vector3(0.0, 0.0, -3.0)
	a.global_position = at
	net.targets[2] = [at, 0.0, 0, ""]
	for i in 6: await physics_frame
	var head: Vector3 = at + Vector3(0.0, 1.0, 0.0)
	var sp: Vector2 = cam.unproject_position(head)
	print("XX avatar at %s, screen %s, behind=%s" % [str(at), str(sp), str(cam.is_position_behind(head))])
	print("XX pick=%d blocked=%s on=%s touch=%s" % [grb._pick(sp), str(grb._ui_blocked(sp)), str(net.on), str(grb.touch != null)])
	# press on him
	var press := InputEventScreenTouch.new()
	press.index = 0; press.pressed = true; press.position = sp
	grb._input(press)
	for i in 4: await physics_frame
	print("XX after press: link_with %d mode %s held_by %d ring %s" % [net.link_with, net.link_mode, net.held_by, str(grb._ring.visible)])
	root.get_viewport().get_texture().get_image().save_png("/downloads/grab_press.png")
	# drag him 2.5 m to the right on screen
	var to := sp + Vector2(260.0, 40.0)
	var ground_before: Vector3 = a.global_position
	var dr := InputEventScreenDrag.new()
	dr.index = 0; dr.position = to; dr.relative = to - sp
	grb._input(dr)
	for i in 8: await physics_frame
	print("XX after drag: avatar %s (moved %.2f m) ring %s" % [str(a.global_position), a.global_position.distance_to(ground_before), str(grb._ring.visible)])
	root.get_viewport().get_texture().get_image().save_png("/downloads/grab_drag.png")
	# let go
	var rel := InputEventScreenTouch.new()
	rel.index = 0; rel.pressed = false; rel.position = to
	grb._input(rel)
	for i in 6: await physics_frame
	var dropped: Vector3 = a.global_position
	for i in 20: await physics_frame
	var stayed: float = a.global_position.distance_to(dropped)
	print("XX after release: link_with %d held_by %d ring %s stayed %.2f m" % [net.link_with, net.held_by, str(grb._ring.visible), stayed])
	var moved: float = dropped.distance_to(at)
	var ok: bool = moved > 0.8 and stayed < 0.6 and not grb._ring.visible and net.link_with == 0
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit()
