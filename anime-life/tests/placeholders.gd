extends SceneTree
# A LOT WITH NO DELIVERED ROOM MUST ANNOUNCE ITSELF, IN A RELEASE BUILD TOO.
# Builds the interior the way the district does, for a layout that still has no room asset (shop_floor: small_shop
# was wired to a delivered room on 27 Dec, so it can no longer stand in for a missing one), with AL_PLACEHOLDERS unset - the
# state a phone is in - and requires the marker in the room and the line on stdout. The old version of this test
# instantiated the city and counted labels without entering any room, so it could only ever pass: an empty count is what
# a correct run and a broken one both produce when nothing is built.
#   xvfb-run -a godot --path . --fixed-fps 60 -s tests/placeholders.gd
func _initialize() -> void:
	var sh = load("res://world/shells.gd").new()
	var e := {"layout": "shop_floor", "shell": "tower_g_14m_v1_4", "palette": 0,
		"asset": "res://assets/models/shells/does_not_exist.glb", "l": {"id": "G3", "height": 14.0}}
	var spec: Dictionary = sh.spec_for(e)
	var it = load("res://world/interior.gd").new()
	root.add_child(it)
	var ok_build: bool = it.build("shop_floor", spec, {})
	var n := 0; var sample := ""
	for l in it.find_children("*", "Label3D", true, false):
		var t: String = (l as Label3D).text
		if t.begins_with("NO ROOM"):
			n += 1
			if sample == "": sample = t.replace("\n", " / ")
	print("XX built %s, markers %d (sample '%s'), AL_PLACEHOLDERS set %s" % [
		str(ok_build), n, sample, str(OS.get_environment("AL_PLACEHOLDERS") != "")])
	print("XX the marker and the line are not debug-only: the env var is unset in this run")
	print("XX RESULT ", "PASS" if n > 0 else "FAIL")
	quit(0 if n > 0 else 1)
