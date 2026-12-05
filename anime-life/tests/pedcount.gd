extends SceneTree
# every label must give the count it says: none 0, few 2, normal 4, many 6
var m
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(12)
	var q = root.get_node_or_null("Quality")
	var ped = m.get_node("Pedestrians")
	var ok := true
	for pair in [[0, 0], [1, 2], [2, 4], [3, 6]]:
		q.people_pick(int(pair[0]))
		await _w(3)
		var got: int = ped.peds.size()
		var label: String = q.people_label()
		var pass_: bool = got == int(pair[1]) and label == ["none", "few", "normal", "many"][int(pair[0])]
		if not pass_: ok = false
		print("PC pick=%d label=%s bodies=%d want=%d %s" % [int(pair[0]), label, got, int(pair[1]), "PASS" if pass_ else "FAIL"])
	print("PC %s" % ("ALL PASS" if ok else "FAILURES"))
	quit()
