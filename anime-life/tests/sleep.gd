extends SceneTree
# Sleep at the bedroom bed: Sleep prompt appears next to the bed, tapping it moves the clock to a random morning hour (6..9). env AL_HOUR=22 to start at night
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await physics_frame
	m.enter("home", Vector3(0, 0.1, 0))
	for i in 6: await physics_frame
	m.interior._set_upstairs(true); for i in 4: await physics_frame
	var pl = m.player; var ok := true
	var bedw: Vector3 = m.interior.global_position + Vector3(2.6, 3.41, 1.67)
	pl.teleport(bedw + Vector3(-1.5, -0.6 + 0.1, 0)); for i in 6: await physics_frame
	m.daynight.hour = 22.0
	var sh: bool = false
	for i in 4: await physics_frame
	print("SLEEP prompt text=", pl.touch.obtn.text, " visible=", pl.touch.obtn.visible)
	if pl.touch.obtn.text != "Sleep": ok = false
	pl.touch._open = true; for i in 4: await physics_frame
	await create_timer(3.4).timeout
	var h: float = m.daynight.hour
	print("SLEEP hour=", h)
	if h < 6.0 or h > 9.2: ok = false
	print("SLEEP ", "PASS" if ok else "FAIL")
	quit()
