extends SceneTree
# Driving HUD: pedals are dead until the key is held, wheel and arrows steer, horn, lights, indicators, hazard, mode toggle. SHOT=1 saves pictures.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _shot(tag: String) -> void:
	if OS.get_environment("SHOT") == "": return
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_drivehud_%s.png" % tag)
func _chk(nm: String, ok: bool) -> int:
	print("DRIVEHUD ", nm, " ", "PASS" if ok else "FAIL"); return 0 if ok else 1
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	p = m.player; var b = m.bus; var h = m.driving; var fails := 0
	p.teleport(b.to_global(Vector3(0.0, 0.95, -2.55))); p.yaw = b._yaw(); b.state = "in"; b._set_inside(true); await _w(25)
	p.touch._open = true; await _w(70)
	fails += _chk("hud shown when seated", h.active and b.state == "seated")
	fails += _chk("stick and jump hidden", not p.touch.base.visible and not p.touch.btn.visible)
	fails += _chk("pedals hidden before the key", not h.nodes.btn_gas.visible)
	var s0: Vector3 = b.global_position
	h.press("btn_gas"); await _w(60); h.release()
	fails += _chk("gas does nothing before the key", b.global_position.distance_to(s0) < 0.05)
	# a short tap on the key does not start it
	h.press("btn_ignition"); await _w(20); h.release(); await _w(5)
	fails += _chk("short tap does not start", not h.engine_on)
	h.press("btn_ignition"); await _w(30)
	var mid: float = h.ign_t
	await _shot("1_ring")
	await _w(40); h.release(); await _w(5)
	fails += _chk("ring fills while held (%.0f)" % mid, mid > 30.0 and mid < 100.0)
	fails += _chk("engine on after the hold", h.engine_on and h.nodes.btn_gas.visible)
	fails += _chk("wheel mode: wheel visible, arrows hidden", h.wheel.visible and not h.nodes.btn_steer_left.visible)
	# steer with the wheel (drag in the wheel's own frame)
	h.press("wheel", 91); h.wheel_deg = 100.0; await _w(30)
	fails += _chk("wheel angle gives steer", h.steer > 0.5)
	h.release(91); await _w(60)
	fails += _chk("wheel snaps back", absf(h.wheel_deg) < 1.0 and h.steer == 0.0)
	# toggle to arrows
	h.press("btn_steer_mode"); h.release(); await _w(3)
	fails += _chk("arrows mode", h.mode == "arrows" and h.nodes.btn_steer_left.visible and not h.wheel.visible)
	h.press("btn_steer_right", 92); h.press("btn_gas", 93); await _w(60)
	var yaw0: float = b.rotation_degrees.y
	await _w(60)
	fails += _chk("arrows steer while driving (multi touch)", h.steer > 0.3 and b.speed > 1.0 and absf(b.rotation_degrees.y - yaw0) > 0.3)
	await _shot("2_arrows")
	h.release(92); h.release(93)
	h.press("btn_steer_mode"); h.release(); await _w(3)
	# lights, indicators, hazard
	h.press("btn_lights"); h.release(); await _w(3)
	fails += _chk("lights on, spot light", h.lights_on and b.fx.spot != null and b.fx.spot.visible)
	h.press("btn_indicator_left"); h.release(); await _w(3)
	fails += _chk("left indicator", h.ind_l and not h.ind_r)
	h.press("btn_indicator_right"); h.release(); await _w(3)
	fails += _chk("right cancels left", h.ind_r and not h.ind_l)
	h.press("btn_hazard"); h.release(); await _w(3)
	fails += _chk("hazard cancels indicators", h.hazard and not h.ind_l and not h.ind_r)
	await _shot("3_lights")
	h.press("btn_horn", 94); await _w(5)
	fails += _chk("horn held", h.horn)
	h.release(94)
	h.release(95)
	# brake to a stop, key off, stand up
	h.press("btn_brake", 96)
	for i in 200:
		await _w(1)
		if absf(b.speed) < 0.1: break
	h.release(96); await _w(5)
	fails += _chk("stopped", absf(b.speed) < 0.3)
	h.press("btn_ignition"); h.release(); await _w(3)
	fails += _chk("tap key stops the engine", not h.engine_on)
	p.touch._open = true; await _w(80)
	fails += _chk("stood up, HUD gone, stick back", b.state == "in" and not h.active and p.touch.base.visible and p.touch.btn.visible)
	print("DRIVEHUD DONE fails=", fails)
	quit(fails)
