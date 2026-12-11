extends SceneTree
# A release build must not show the red "PLACEHOLDER: ..." signs. They are on only while AL_PLACEHOLDERS is set.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var n := 0
	var sample := ""
	for l in m.find_children("*", "Label3D", true, false):
		var t: String = (l as Label3D).text
		if t.begins_with("PLACEHOLDER"):
			n += 1
			if sample == "": sample = t
	print("XX placeholder labels %d (sample '%s'), env %s" % [n, sample, OS.get_environment("AL_PLACEHOLDERS")])
	var want: bool = OS.get_environment("AL_PLACEHOLDERS") != ""
	var ok: bool = (n > 0) if want else (n == 0)
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit()
