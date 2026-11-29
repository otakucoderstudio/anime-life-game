extends SceneTree
## Headless check for ALSettings: defaults, save/load round trip, and the
## pre-version-2 rule that keeps an old tier out of a raised default.
##   godot --headless --path godot-3d --script res://tests/settings_roundtrip.gd

func _initialize() -> void:
	var d0 := ALSettings.gfx_load()
	print("SETTEST defaults auto=", d0.auto, " fps=", d0.fps, " level=", d0.level, " has_level=", d0.has_level)
	ALSettings.gfx_save(false, true, 1)
	var d1 := ALSettings.gfx_load()
	print("SETTEST roundtrip auto=", d1.auto, " fps=", d1.fps, " level=", d1.level, " has_level=", d1.has_level)
	var old := ConfigFile.new()
	old.set_value("g", "ver", 1)
	old.set_value("g", "level", 1)
	old.set_value("g", "auto", false)
	old.save(ALSettings.GFX_PATH)
	var d2 := ALSettings.gfx_load()
	print("SETTEST oldver level=", d2.level, " has_level=", d2.has_level, " auto=", d2.auto)
	var v0 := ALSettings.vol_load({"Music": 0.8, "Ambience": 0.8, "SFX": 0.8})
	print("SETTEST vols default music=", v0.Music)
	ALSettings.vol_save({"Music": 0.3, "Ambience": 0.5, "SFX": 1.0})
	var v1 := ALSettings.vol_load({"Music": 0.8, "Ambience": 0.8, "SFX": 0.8})
	print("SETTEST vols roundtrip music=", v1.Music, " sfx=", v1.SFX)
	for p in [ALSettings.GFX_PATH, ALSettings.AUDIO_PATH]:
		var dir := DirAccess.open("user://")
		if dir and dir.file_exists(p.get_file()): dir.remove(p.get_file())
	quit()
