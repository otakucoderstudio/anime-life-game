extends SceneTree
# Doors no longer open by themselves: next to a door the Open button shows, and the door opens only after the tap.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player; var fails := 0
	for dr in m.doors:
		if not ["cafe", "supermarket", "home", "metro"].has(String(dr.kind)): continue
		var ret: Vector3 = Vector3(dr.ret[0], 0.1, dr.ret[2]) if dr.has("ret") else Vector3(dr.side * 6.2, 0.1, dr.p[2])
		p.teleport(Vector3(dr.p[0], 0.1, dr.p[2]))
		for i in 40: await physics_frame
		var stayed: bool = m.inside_kind == ""
		var shown: bool = p.touch.obtn.visible
		p.touch._open = true
		for i in 40: await physics_frame
		var entered: bool = m.inside_kind == dr.kind
		# inside: stand at the door wall, nothing happens until tapped
		var sp: Dictionary = m.interior_specs[dr.kind]
		p.teleport(m.interior.global_position + Vector3(float(sp.door_x), 0.1, -float(sp.hz) + 0.6))
		for i in 40: await physics_frame
		var still_in: bool = m.inside_kind == dr.kind
		var shown_in: bool = p.touch.obtn.visible
		p.touch._open = true
		for i in 40: await physics_frame
		var out: bool = m.inside_kind == ""
		var ok: bool = stayed and shown and entered and still_in and shown_in and out
		if not ok: fails += 1
		print("DOORPROMPT ", dr.kind, " stayed_outside=", stayed, " button=", shown, " entered_on_tap=", entered, " stayed_inside=", still_in, " exit_button=", shown_in, " exited_on_tap=", out, " ", "PASS" if ok else "FAIL")
		if m.inside_kind != "": m.exit_interior()
		for i in 10: await physics_frame
	# a plain walk by (never reaching the door) shows no button
	p.teleport(Vector3(0, 0.1, -20)); for i in 20: await physics_frame
	var idle: bool = not p.touch.obtn.visible
	print("DOORPROMPT no button away from doors=", idle, " fails=", fails)
	quit()
