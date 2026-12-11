extends SceneTree
## Headless check for ALSave: write, read back, back up, recover from a corrupt
## main file. Run with:
##   godot --headless --path godot-3d --script res://tests/save_roundtrip.gd

func _initialize() -> void:
	ALSave.erase()
	print("SAVETEST empty=", ALSave.read().is_empty())
	ALSave.write({"stats": {"money": 77}, "min": 1234.0})
	var d := ALSave.read()
	print("SAVETEST roundtrip ver=", d.get("ver"), " money=", d.get("stats", {}).get("money"), " min=", d.get("min"))
	ALSave.write({"stats": {"money": 88}})
	var d2 := ALSave.read()
	print("SAVETEST second money=", d2.get("stats", {}).get("money"), " backup=", FileAccess.file_exists(ALSave.BACKUP))
	var f := FileAccess.open(ALSave.PATH, FileAccess.WRITE)
	f.store_string("not json{")
	f.close()
	print("SAVETEST recovered money=", ALSave.read().get("stats", {}).get("money"))
	ALSave.erase()
	print("SAVETEST erased=", ALSave.read().is_empty())
	quit()
