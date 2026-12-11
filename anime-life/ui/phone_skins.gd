class_name PhoneSkins
extends RefCounted
# Rich9 UI skins v2 (Hotaru): 9 looks x 5 screens, text-free PNGs sized to each look's canvas; the game draws labels on top.
# Data only: nothing in the game opens these yet (the phone button opens the map). v1 skins are not in the repo, so there is no fallback to keep selectable here.
const DIR := "res://assets/phones/skins_v2/"

static func looks() -> Array:
	var out := []
	for d in DirAccess.get_directories_at(DIR):
		if d.begins_with("ui_"): out.append(d)
	out.sort()
	return out

# {accent: Color, screens: {name: {tex: Texture2D, size: Vector2i}}}; Scroll Roll names carry _closed / _extended suffixes in their file names
static func load_look(look: String) -> Dictionary:
	var j = JSON.parse_string(FileAccess.get_file_as_string(DIR + look + "/skin.json"))
	if j == null: return {}
	var screens := {}
	for k in j.screens:
		var s: Dictionary = j.screens[k]
		screens[k] = {"tex": load(DIR + look + "/" + s.file), "size": Vector2i(int(s.size[0]), int(s.size[1]))}
	return {"accent": Color(j.accent), "screens": screens}
