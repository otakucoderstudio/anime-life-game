# THE SAVE FILE, ROUND TRIPPED AND ABUSED: write a state, read it back, then corrupt the file and check the game would still
# start with an empty state instead of failing.
extends SceneTree
func _initialize() -> void:
	var sv = load("res://world/save.gd").new(); root.add_child(sv)
	for n in ["save.json", "save.tmp", "save.bad.json"]:
		var p: String = "user://" + n
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var state := {"balance": 850, "hour": 13.5, "pos": [1.5, 0.1, -3.25], "yaw": 1.2, "room": "cafe", "owned": ["phone_a"], "mission": {"state": "carrying", "deadline": 15.0}}
	print("SAVE write=%s" % str(sv.write(state)))
	var back: Dictionary = sv.read()
	print("SAVE read version=%d balance=%s hour=%s room=%s owned=%s mission=%s" % [int(back.get("version", -1)), str(back.get("balance")), str(back.get("hour")), String(back.get("room", "")), str(back.get("owned")), str(back.get("mission"))])
	# corrupt it and read again
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	var after: Dictionary = sv.read()
	print("SAVE corrupt read -> %s ; bad file kept=%s ; fresh state keys=%d" % [str(after), str(FileAccess.file_exists("user://save.bad.json")), after.size()])
	quit(0)
