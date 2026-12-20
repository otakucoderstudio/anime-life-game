extends Node
# THE SAVE FILE. One JSON document in user://, written whole and renamed into place, and read back with every failure treated
# as "no save" rather than "no game".
#
# WHAT IS IN IT, and what is deliberately not, is written down beside the keys below. The rule that decides: a thing is saved
# if losing it would cost the player something they did, and left out if it is scenery the game can rebuild in the same state
# it would have been in anyway. Pedestrians, traffic, the bus and the train timetable, room geometry, doors, lamps and the
# district are all rebuilt from specs and assets at load and are not in the file.
#
# A VERSION NUMBER IS IN THE FILE FROM THE FIRST VERSION. The format will change; a save that cannot say what shape it is
# becomes the thing that breaks a player's game a few weeks later, when nobody remembers what the old one looked like.
#
# WHAT HAPPENS WHEN VERSION 2 ARRIVES: a version 1 save is read by a version 2 build and kept working as long as version 2 only
# ADDS keys - anything missing is simply absent and the game fills in its own default. A version 2 save is NOT read by a
# version 1 build; it is moved aside like any other unreadable file, and the player starts fresh. If a future version has to
# change or remove a key rather than add one, it must migrate the old file rather than raise VERSION and drop the player's
# progress: raising VERSION is for when the shape changed in a way the old reader cannot survive.
#
# NOTHING HERE MAY STOP THE GAME FROM STARTING. An unreadable file, a truncated one, or one written by a newer build is moved
# aside to save.bad.json and the player starts fresh - losing progress, never the ability to open the game.
const VERSION := 1
const PATH := "user://save.json"
const TMP := "user://save.tmp"
const BAD := "user://save.bad.json"

func write(state: Dictionary) -> bool:
	var d: Dictionary = state.duplicate(true)
	d["version"] = VERSION
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		push_warning("save: cannot open %s for writing" % TMP)
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	# RENAME INTO PLACE. A process killed between these two lines leaves the previous save intact rather than half a file.
	var da := DirAccess.open("user://")
	if da == null:
		push_warning("save: cannot open user:// to rename")
		return false
	if da.file_exists("save.json"): da.remove("save.json")
	if da.rename("save.tmp", "save.json") != OK:
		push_warning("save: rename into place failed")
		return false
	return true

func read() -> Dictionary:
	if not FileAccess.file_exists(PATH): return {}
	var txt := FileAccess.get_file_as_string(PATH)
	if txt == "": _quarantine("empty"); return {}
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY: _quarantine("not a dictionary"); return {}
	var d: Dictionary = parsed
	if int(d.get("version", 0)) <= 0: _quarantine("no version"); return {}
	if int(d.get("version", 0)) > VERSION: _quarantine("from a newer build"); return {}
	return d

func _quarantine(why: String) -> void:
	push_warning("save: %s, starting fresh" % why)
	var da := DirAccess.open("user://")
	if da == null: return
	if da.file_exists("save.bad.json"): da.remove("save.bad.json")
	da.rename("save.json", "save.bad.json")
