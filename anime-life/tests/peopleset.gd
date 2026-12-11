extends SceneTree
# The people setting: none / few / normal / many must change the street live, with no restart, and "none" must free the
# bodies rather than hide them.
var m
var ped
var Q
var fails := 0
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(20)
	Q = root.get_node_or_null("/root/Quality")
	ped = m.get_node_or_null("Pedestrians")
	_ck("pedestrians node exists", ped != null, str(ped))
	Q.people = -1   # the saved setting from an earlier run must not decide what this test measures
	ped._apply()
	await _w(6)
	_ck("tier sets the default count", Q.people < 0 and ped.peds.size() == ped.want(),
		"people=%d tier=%d count=%d want=%d" % [Q.people, Q.tier, ped.peds.size(), ped.want()])
	# the labels are an index: none 0, few 2, normal 4, many 6 bodies
	for pair in [[3, 6], [2, 4], [1, 2], [0, 0]]:
		var n: int = int(pair[0]); var want_n: int = int(pair[1])
		Q.people_pick(n)
		await _w(6)
		var live := 0
		for c in ped.get_children():
			if c is Node3D and not c.is_queued_for_deletion(): live += 1
		_ck("pick %d (%s) -> %d bodies" % [n, Q.people_label(), want_n], ped.peds.size() == want_n and live == want_n,
			"peds=%d children=%d label=%s" % [ped.peds.size(), live, Q.people_label()])
	Q.people_pick(0)
	await _w(10)
	var any_mesh := false
	for c in ped.get_children():
		if c is Node3D and not c.is_queued_for_deletion(): any_mesh = true
	_ck("none frees the bodies, not hides them", not any_mesh and ped.get_child_count() == 0,
		"children=%d peds=%d" % [ped.get_child_count(), ped.peds.size()])
	Q.people_pick(2)
	await _w(10)
	_ck("back up to normal after none", ped.peds.size() == 4, "peds=%d" % ped.peds.size())
	print("PS %d checks failed" % fails)
	quit()
func _ck(name: String, ok: bool, detail: String) -> void:
	if not ok: fails += 1
	print("PS %-42s %s  %s" % [name, "PASS" if ok else "FAIL", detail])
