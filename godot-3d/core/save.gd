class_name ALSave
extends RefCounted
## Save file: one JSON dictionary in user://, with a version field, a backup of
## the previous write, and a fallback to that backup when the main file is
## unreadable. File I/O only; the game decides what goes in the dictionary.

const PATH := "user://save.json"
const BACKUP := "user://save.json.bak"
const VERSION := 2

static func write(d:Dictionary) -> bool:
	var out := d.duplicate(true)
	out["ver"] = VERSION
	if FileAccess.file_exists(PATH):
		var old := FileAccess.get_file_as_string(PATH)
		if old != "":
			var b := FileAccess.open(BACKUP, FileAccess.WRITE)
			if b:
				b.store_string(old)
				b.close()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("save: cannot write " + PATH)
		return false
	f.store_string(JSON.stringify(out))
	f.close()
	return true

static func read() -> Dictionary:
	for p in [PATH, BACKUP]:
		var d := _read_one(p)
		if not d.is_empty():
			return migrate(d)
	return {}

static func _read_one(p:String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("save: unreadable " + p)
		return {}
	return parsed

static func migrate(d:Dictionary) -> Dictionary:
	var v := int(d.get("ver", 1))
	# v1 had no version field at all; nothing to move, the keys are unchanged.
	if v < VERSION:
		d["ver"] = VERSION
	return d

static func erase() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for n in ["save.json", "save.json.bak"]:
		if dir.file_exists(n):
			dir.remove(n)
