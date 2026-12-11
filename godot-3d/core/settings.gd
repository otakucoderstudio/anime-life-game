class_name ALSettings
extends RefCounted
## Persisted player settings: graphics tier and audio volumes. Two small
## ConfigFiles in user://, with the migration rules that already shipped.
## File I/O only; the game decides what the values mean.

const GFX_PATH := "user://gfx.cfg"
const GFX_VERSION := 4
const AUDIO_PATH := "user://audio.cfg"
const CTL_PATH := "user://controls.cfg"
const PHONE_PATH := "user://phone.cfg"

static func gfx_save(auto:bool, fps:bool, level:int) -> void:
	var c := ConfigFile.new()
	c.set_value("g", "ver", GFX_VERSION)
	c.set_value("g", "level", level)
	c.set_value("g", "auto", auto)
	c.set_value("g", "fps", fps)
	c.save(GFX_PATH)

static func gfx2_save(gs:Dictionary, preset:int, auto:bool, fps:bool) -> void:
	var c := ConfigFile.new()
	c.set_value("g", "ver", GFX_VERSION)
	c.set_value("g", "preset", preset)
	c.set_value("g", "auto", auto)
	c.set_value("g", "fps", fps)
	for k in gs.keys():
		c.set_value("s", k, gs[k])
	c.save(GFX_PATH)

static func gfx2_load() -> Dictionary:
	var out := {"auto": true, "fps": false, "preset": 1, "has": false, "s": {}}
	var c := ConfigFile.new()
	if c.load(GFX_PATH) != OK:
		return out
	out["auto"] = bool(c.get_value("g", "auto", true))
	out["fps"] = bool(c.get_value("g", "fps", false))
	if int(c.get_value("g", "ver", 0)) >= GFX_VERSION and c.has_section_key("g", "preset"):
		out["preset"] = int(c.get_value("g", "preset", 1))
		out["has"] = true
		if c.has_section("s"):
			for k in c.get_section_keys("s"):
				out["s"][k] = c.get_value("s", k)
	return out

static func gfx_load() -> Dictionary:
	var out := {"auto": true, "fps": false, "level": 1, "has_level": false}
	var c := ConfigFile.new()
	if c.load(GFX_PATH) != OK:
		return out
	out["auto"] = bool(c.get_value("g", "auto", true))
	out["fps"] = bool(c.get_value("g", "fps", false))
	# saves from before the quality raise keep their old level only if they were
	# already on the top tier
	if int(c.get_value("g", "ver", 0)) >= GFX_VERSION:
		out["level"] = int(c.get_value("g", "level", 1))
		out["has_level"] = true
	return out

static func vol_load(defaults:Dictionary) -> Dictionary:
	var out := defaults.duplicate()
	var cf := ConfigFile.new()
	if cf.load(AUDIO_PATH) == OK:
		for k in out.keys():
			out[k] = float(cf.get_value("vol", k, out[k]))
	return out

static func vol_save(vols:Dictionary) -> void:
	var cf := ConfigFile.new()
	for k in vols.keys():
		cf.set_value("vol", k, vols[k])
	cf.save(AUDIO_PATH)

static func ctl_load() -> Dictionary:
	var out := {"sens": 1.0, "invy": false, "fp": false}
	var cf := ConfigFile.new()
	if cf.load(CTL_PATH) != OK:
		return out
	out["sens"] = clampf(float(cf.get_value("c", "sens", 1.0)), 0.4, 2.5)
	out["invy"] = bool(cf.get_value("c", "invy", false))
	out["fp"] = bool(cf.get_value("c", "fp", false))
	return out

static func ctl_save(sens:float, invy:bool, fp:bool = false) -> void:
	var cf := ConfigFile.new()
	cf.set_value("c", "sens", clampf(sens, 0.4, 2.5))
	cf.set_value("c", "invy", invy)
	cf.set_value("c", "fp", fp)
	cf.save(CTL_PATH)

static func phone_load() -> Dictionary:
	var out := {"wp": 0, "dark": false}
	var cf := ConfigFile.new()
	if cf.load(PHONE_PATH) != OK:
		return out
	out["wp"] = clampi(int(cf.get_value("p", "wp", 0)), 0, 5)
	out["dark"] = bool(cf.get_value("p", "dark", false))
	return out

static func phone_save(wp:int, dark:bool) -> void:
	var cf := ConfigFile.new()
	cf.set_value("p", "wp", clampi(wp, 0, 5))
	cf.set_value("p", "dark", dark)
	cf.save(PHONE_PATH)
