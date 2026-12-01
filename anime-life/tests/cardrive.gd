extends SceneTree
# Enter the parked car, start it with the key, drive, watch the fuel percentage drop, stop, get out. SHOT=1 saves pictures.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _shot(tag: String) -> void:
	if OS.get_environment("SHOT") == "": return
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_cardrive_%s.png" % tag)
func _chk(nm: String, ok: bool) -> int:
	print("CARDRIVE ", nm, " ", "PASS" if ok else "FAIL"); return 0 if ok else 1
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	p = m.player; var c = m.car; var h = m.driving; var fails := 0
	fails += _chk("car spot free", c._free_at(c.global_transform))
	p.teleport(c.door_world() + Vector3(0.6, 0.1, 0)); await _w(25)
	fails += _chk("Enter prompt", p.touch.obtn.visible and p.touch.obtn.text == "Enter")
	p.touch._open = true; await _w(60)
	fails += _chk("driving state, HUD with fuel gauge", c.state == "driving" and h.active and h.fuel_frame.visible)
	var s0: Vector3 = c.global_position
	h.press("btn_gas"); await _w(40); h.release()
	fails += _chk("gas dead before the key", c.global_position.distance_to(s0) < 0.05)
	h.press("btn_ignition"); await _w(70); h.release(); await _w(5)
	fails += _chk("engine on", h.engine_on)
	await _shot("1_seat")
	h.press("btn_gas", 93); await _w(180)
	var d: float = c.global_position.distance_to(s0)
	fails += _chk("moved %.1f m, speed %.1f" % [d, c.speed], d > 10.0 and c.speed > 5.0)
	fails += _chk("fuel dropped to %.2f%%" % c.fuel, c.fuel < 99.9 and c.fuel > 90.0)
	fails += _chk("label shows percent: " + h.fuel_label.text, h.fuel_label.text.ends_with("%"))
	await _shot("2_drive")
	h.release(93)
	h.press("btn_brake", 96)
	for i in 300:
		await _w(1)
		if absf(c.speed) < 0.1: break
	h.release(96); await _w(5)
	fails += _chk("stopped", absf(c.speed) < 0.3)
	# drain the tank: the engine dies and gas does nothing
	c.fuel = 0.3; h.gas = 0.0
	h.press("btn_gas", 93); await _w(240); h.release(93)
	fails += _chk("empty tank kills the engine (fuel %.2f, on=%s)" % [c.fuel, h.engine_on], c.fuel <= 0.0 and not h.engine_on)
	await _w(200)
	p.touch._open = true; await _w(40)
	fails += _chk("got out, stick back", c.state == "out" and not h.active and p.touch.base.visible)
	print("CARDRIVE DONE fails=", fails)
	quit(fails)
