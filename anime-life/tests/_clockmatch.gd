# THE PHONE AND THE WORLD TELL THE SAME TIME. Three hours, the phone's own clock string against the world's hour.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_clockmatch.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	var ph = m.get_node_or_null("PhoneHost")
	if ph == null: print("CLOCK no PhoneHost"); quit(1); return
	var bad := 0
	for h in [6.0, 12.0, 20.5]:
		m.daynight.hour = h
		var shown: String = ph._hm()
		var want := "%02d:%02d" % [int(floor(h)), int(floor(fposmod(h, 1.0) * 60.0))]
		var ok: bool = shown == want
		if not ok: bad += 1
		print("CLOCK world hour %.1f -> phone %s, wanted %s %s" % [h, shown, want, "OK" if ok else "WRONG"])
	print("CLOCK %s" % ("PASS" if bad == 0 else "FAIL"))
	quit(0 if bad == 0 else 2)
