# WHERE MAIN.TSCN'S LOAD TIME GOES. Each world builder is timed on its own, in the order main.gd runs them, printing as it
# goes so a phase that outlives the call still leaves its predecessors' numbers behind.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_loadtime.gd
extends SceneTree

var t0 := 0

func _mark(label: String) -> void:
	var now := Time.get_ticks_msec()
	print("LOADTIME %-14s %6d ms (total %d ms)" % [label, now - t0, now - _start])
	t0 = now

var _start := 0

func _initialize() -> void:
	_start = Time.get_ticks_msec()
	t0 = _start
	var d = load("res://world/district.gd").new(); root.add_child(d); d.build(); _mark("district")
	var ff = load("res://world/farfield.gd").new(); root.add_child(ff); ff.build(); _mark("farfield")
	var ml = load("res://world/mall.gd").new(); root.add_child(ml); ml.build(); _mark("mall")
	var zn = load("res://world/zones.gd").new(); root.add_child(zn); zn.build(); _mark("zones")
	var dn = load("res://world/daynight.gd").new(); root.add_child(dn); dn.build(); _mark("daynight")
	var rl = load("res://world/rail.gd").new(); root.add_child(rl); rl.build(); _mark("rail")
	var nl = load("res://world/nightlights.gd").new(); root.add_child(nl); nl.build(); _mark("nightlights")
	print("LOADTIME done")
	quit()
