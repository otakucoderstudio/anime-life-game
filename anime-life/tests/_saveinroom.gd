# SAVING INSIDE A ROOM AND COMING BACK INTO IT. Pass one (AL_PASS=save) enters the cafe and saves; pass two (AL_PASS=check)
# starts the game with that file and prints where the player is.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var pass_name := OS.get_environment("AL_PASS")
	if pass_name == "save":
		var ret := Vector3(9.6, 0.1, -4.0)
		for d in m.doors:
			if String(d.get("kind", "")) == "cafe" and d.has("ret"):
				ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
		await m._enter_fade("cafe", ret)
		for i: int in 10: await process_frame
		m.save_now("inside the cafe")
		print("SAVEINROOM saved inside='%s' pos=%s" % [m.inside_kind, str(m.player.global_position)])
	else:
		for i: int in 20: await process_frame
		print("SAVEINROOM resumed inside='%s' balance=%d pos=%s" % [m.inside_kind, m.mission.balance, str(m.player.global_position)])
	quit(0)
