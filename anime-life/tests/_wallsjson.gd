extends SceneTree
func _initialize() -> void:
	var p := "res://data/east_town_v293/et_house_1_sand_shed_walls_v1.json"
	print("JSON exists %s" % str(FileAccess.file_exists(p)))
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		print("JSON open FAILED err %d" % FileAccess.get_open_error()); quit(); return
	var txt := f.get_as_text()
	print("JSON bytes %d" % txt.length())
	var j = JSON.parse_string(txt)
	print("JSON parsed type %s" % type_string(typeof(j)))
	if j is Dictionary: print("JSON keys %s" % str(j.keys()))
	quit()
