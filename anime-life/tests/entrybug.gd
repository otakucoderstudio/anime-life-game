extends SceneTree
# Is a room that will not build on a direct entry from the street a phone-shop problem or a first-entry problem?
# Each kind is tried as the FIRST thing the game does after the street loads, in a fresh main scene.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/entrybug.gd
var m

func _initialize():
	for kind in ["phone", "cafe", "konbini", "supermarket", "ramen", "library", "home"]:
		if m != null:
			m.queue_free()
			await process_frame
		m = load("res://world/main.tscn").instantiate(); root.add_child(m)
		for i in 6: await process_frame
		var spec: Dictionary = m.interior_specs.get(kind, {})
		m._enter_fade(kind, Vector3(0, 0.1, 0))
		for i in 26: await process_frame
		var room = m.interior
		print("DIRECT ", kind, " spec=", spec.size() > 0, " interior=", room != null, " inside_kind='", m.inside_kind, "' player=", m.player.global_position, " same_as_spec=", (spec.has("hx") if room == null else true))
	quit()
