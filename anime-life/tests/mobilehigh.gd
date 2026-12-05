extends SceneTree
# High on a phone vs High on a desktop: the phone keeps shadows, outlines and full water, drops to 720p and trims
# traffic; the desktop tier is unchanged. AL_TIER=2 pins the tier for this test.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var Q = root.get_node("Quality")
	Q.manual = true; Q.set_tier(2)
	var d: Dictionary = Q.cfg()
	var desk_ok: bool = int(d.render_h) == 0 and int(d.cars) == 10 and int(d.npcs) == 14 and bool(d.shadows) and bool(d.outline) and String(d.water) == "full"
	print("MH desktop render_h=", d.render_h, " cars=", d.cars, " npcs=", d.npcs, " shadows=", d.shadows, " outline=", d.outline, " water=", d.water, " ok=", desk_ok)
	OS.set_environment("AL_MOBILE", "1")
	Q.set_tier(2)
	var p: Dictionary = Q.cfg()
	var cs: Vector2i = root.content_scale_size
	var mob_ok: bool = int(p.render_h) == 720 and int(p.cars) == 6 and int(p.npcs) == 8 and bool(p.shadows) and bool(p.outline) and String(p.water) == "full" and bool(p.get("bus_v11", false))
	var win_ok: bool = cs == Vector2i(1280, 720)
	print("MH phone   render_h=", p.render_h, " cars=", p.cars, " npcs=", p.npcs, " shadows=", p.shadows, " outline=", p.outline, " water=", p.water, " bus=", p.get("bus_v11", false), " scale=", cs, " ok=", mob_ok, " win=", win_ok)
	# the lower tiers must not change on a phone
	Q.set_tier(0); var e: Dictionary = Q.cfg()
	var low_ok: bool = int(e.render_h) == 720 and int(e.cars) == 3 and int(e.npcs) == 4 and not bool(e.shadows)
	print("MH economy render_h=", e.render_h, " cars=", e.cars, " npcs=", e.npcs, " shadows=", e.shadows, " ok=", low_ok)
	print("MH ", "PASS" if desk_ok and mob_ok and win_ok and low_ok else "FAIL")
	quit()
