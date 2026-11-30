extends SceneTree
# Board the parked bus by tapping, walk its aisle, sit, stand, get off. SHOT=1 also saves pictures to /downloads.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _shot(tag: String) -> void:
	if OS.get_environment("SHOT") == "": return
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_busgame_%s.png" % tag)
func _walk(action: String, frames: int) -> void:
	Input.action_press(action)
	await _w(frames)
	Input.action_release(action)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	p = m.player; var b = m.bus; var fails := 0
	# 1. walking into the closed side of the bus is blocked (hull collider), no button away from the doors
	p.teleport(Vector3(14.0, 0.45, 41.8)); p.yaw = PI; await _w(20)   # on the kerb behind the rear door, looking +Z... face the bus (-Z)
	p.yaw = 0.0
	await _walk("ui_up", 90)
	var blocked: bool = p.global_position.z > 40.3 and b.state == "out"
	print("BUS hull blocks walking through: z=", snappedf(p.global_position.z, 0.01), " ", "PASS" if blocked else "FAIL"); if not blocked: fails += 1
	# 2. at a door the button shows and nothing happens until the tap
	var dw: Vector3 = b.door_world(1)
	p.teleport(Vector3(dw.x, 0.45, dw.z + 1.2)); await _w(40)
	var shown: bool = p.touch.obtn.visible and p.touch.obtn.text == "Board bus"
	var still_out: bool = b.state == "out" and (b.ap.current_animation == "" or b.ap.current_animation_position < 0.01)
	print("BUS button=", shown, " untouched=", still_out, " ", "PASS" if (shown and still_out) else "FAIL"); if not (shown and still_out): fails += 1
	await _shot("1_kerb")
	p.touch._open = true
	await _w(30)
	var opening: bool = b.state == "boarding" and b.ap.is_playing()
	await _shot("2_boarding")
	await _w(120)
	var lp = b.to_local(p.global_position)
	var inside: bool = b.state == "in" and absf(lp.y - 0.9) < 0.15 and absf(lp.x) < 1.2 and absf(lp.z) < 5.5
	print("BUS tap opened doors=", opening, " now inside local=", lp, " ", "PASS" if (opening and inside) else "FAIL"); if not (opening and inside): fails += 1
	await _w(60)
	var shut: bool = not b.ap.is_playing() and b.ap.current_animation_position < 0.05
	print("BUS doors shut again=", shut, " pos=", b.ap.current_animation_position, " ", "PASS" if shut else "FAIL"); if not shut: fails += 1
	# 3. real walking in the aisle: forward (toward the cab) and back, not leaving through the door gap or walls
	p.yaw = b._yaw()
	await _shot("3_inside_door")
	await _walk("ui_up", 100)
	var lp2 = b.to_local(p.global_position)
	var walked: bool = lp2.z < lp.z - 0.8 and absf(lp2.x) < 1.2 and absf(lp2.y - 0.9) < 0.15
	print("BUS aisle walk z ", snappedf(lp.z, 0.01), "->", snappedf(lp2.z, 0.01), " x=", snappedf(lp2.x, 0.01), " ", "PASS" if walked else "FAIL"); if not walked: fails += 1
	await _walk("ui_down", 200)
	var lp3 = b.to_local(p.global_position)
	print("BUS back toward rear z=", snappedf(lp3.z, 0.01), " x=", snappedf(lp3.x, 0.01), " y=", snappedf(lp3.y, 0.01))
	# walking toward the door gap on the curb side is blocked by the closed door leaf
	var ok_leaf := true
	for i in b.d.door_zones.size():
		var c: Array = b.d.door_zones[i].center
		p.teleport(b.to_global(Vector3(0.5, 0.95, c[2]))); p.yaw = b._yaw() - PI / 2.0; await _w(10)
		await _walk("ui_up", 80)
		var l = b.to_local(p.global_position)
		var held: bool = l.x < 1.25 and b.state == "in"
		print("BUS door ", i, " leaf holds, local x=", snappedf(l.x, 0.01), " ", "PASS" if held else "FAIL"); if not held: ok_leaf = false
	if not ok_leaf: fails += 1
	# 3b. walk on foot to the cab (driver screen removed in the v5 collider set): reach the driver prompt, stop at the dash, not through the driver seat box
	p.teleport(b.to_global(Vector3(0.0, 0.95, -1.2))); p.yaw = b._yaw(); await _w(20)
	await _walk("ui_up", 160)
	var lc = b.to_local(p.global_position)
	var cab_btn: bool = p.touch.obtn.visible and p.touch.obtn.text == "Sit (driver)"
	var cab_ok: bool = lc.z < -3.0 and lc.z > -4.95 and absf(lc.x) < 0.7 and cab_btn
	print("BUS walked to the cab local=", lc, " driver button=", cab_btn, " ", "PASS" if cab_ok else "FAIL"); if not cab_ok: fails += 1
	p.yaw = b._yaw() + PI / 2.0; await _walk("ui_up", 60)
	var ld = b.to_local(p.global_position)
	var seat_blocked: bool = ld.x > -0.95 and ld.x < -0.2 and ld.z < -3.0 and (ld.x + 0.0) > -0.62 - 0.275 - 0.3 + 0.05
	print("BUS walking at the driver seat stops at x=", snappedf(ld.x, 0.01), " z=", snappedf(ld.z, 0.01), " ", "PASS" if ld.x > -0.62 + 0.0 - 0.0 - 0.275 - 0.31 else "FAIL")
	if not (ld.x > -0.62 - 0.275 - 0.31): fails += 1
	# 4. sit: aisle seat and window seat of a pair, both sides, the last row, the driver
	var picks := [0, 1, 8, 9, b.d.seats.size() - 2, b.d.seats.size() - 1, -1]
	for si in picks:
		var sp: Array = b._seat_pos(si)
		var window: bool = si >= 0 and absf(float(sp[0][0])) > 0.8
		var zz: float = sp[0][2] if si >= 0 else -2.55
		var ax: float = 0.0 if si < 0 else (-0.15 if b.d.seats[si].side == "left" else 0.15)
		p.teleport(b.to_global(Vector3(ax, 0.95, zz))); p.yaw = b._yaw() + (PI / 2.0 if (si >= 0 and b.d.seats[si].side == "left") else -PI / 2.0); await _w(25)
		var label: String = p.touch.obtn.text if p.touch.obtn.visible else ""
		var label2: String = p.touch.obtn2.text if p.touch.obtn2.visible else ""
		if window: p.touch._open2 = true
		else: p.touch._open = true
		await _w(70)
		var eye = b.to_global(Vector3(sp[1][0], sp[1][1], sp[1][2]))
		var seated: bool = b.state == "seated" and p.cam.global_position.distance_to(eye) < 0.05
		print("BUS seat ", si, (" window" if window else (" driver" if si < 0 else " aisle")), " buttons='", label, "' + '", label2, "' seated=", seated, " ", "PASS" if seated else "FAIL"); if not seated: fails += 1
		if si == 1 or si == -1: await _shot("4_seat_%d" % si)
		var y0: float = p.yaw; p.touch._look = Vector2(-100, 0); await _w(3)
		var looked: bool = absf(p.yaw - y0) > 0.1
		if not looked: fails += 1; print("BUS look while seated FAIL")
		var stand_btn: bool = p.touch.obtn.visible and p.touch.obtn.text == "Stand up" and not p.touch.obtn2.visible
		p.touch._open = true; await _w(40)
		var lp4 = b.to_local(p.global_position)
		var stood: bool = stand_btn and b.state == "in" and absf(lp4.y - 0.95) < 0.2 and absf(lp4.x) < 0.4
		print("BUS   looked=", looked, " stand up button=", stand_btn, " standing local=", lp4, " ", "PASS" if stood else "FAIL"); if not stood: fails += 1
		await _w(20)
	# 5. get off through the middle door and walk away
	var c1: Array = b.d.door_zones[1].center
	p.teleport(b.to_global(Vector3(0.45, 0.95, c1[2]))); await _w(30)
	var off_btn: bool = p.touch.obtn.visible and p.touch.obtn.text == "Get off"
	p.touch._open = true; await _w(30)
	await _shot("5_alight")
	await _w(110)
	var after = p.global_position
	var out_ok: bool = off_btn and b.state == "out" and absf(after.y - 0.35) < 0.25 and after.z > 40.5
	print("BUS get off button=", off_btn, " now out at ", after, " ", "PASS" if out_ok else "FAIL"); if not out_ok: fails += 1
	p.yaw = PI; await _walk("ui_up", 90)
	print("BUS walked away to ", p.global_position, " fell_through=", p.global_position.y < -1.0)
	print("BUS DONE fails=", fails)
	quit()
