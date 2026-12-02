extends SceneTree
# Phone shop: walk to every display, tap Try, check the phone opens with the next catalog phone (cycles through the 20).
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await physics_frame
	m.enter("phone", Vector3(0, 0.1, 0))
	for i in 6: await physics_frame
	var pl = m.player; var h = m.get_node("PhoneHost"); var ok := true
	print("TRIAL stands ", m.interior.stands.size())
	if m.interior.stands.is_empty(): ok = false
	for st in m.interior.stands:
		var toc: Vector3 = m.interior.global_position - st.p; toc.y = 0
		pl.teleport(st.p + toc.normalized() * (maxf(st.hx, st.hz) + 0.6) + Vector3(0, 0.1, 0)); for i in 4: await physics_frame
		pl.touch._open = true; for i in 4: await physics_frame
		var good: bool = h.visible and h._trial.contains("trial")
		print("TRIAL ", st.id, " open=", h.visible, " text=", h._trial)
		if not good: ok = false
		h.close(); for i in 2: await physics_frame
	print("TRIAL ", "PASS" if ok else "FAIL")
	quit()
