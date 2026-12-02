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
		pl.teleport(st.p + toc.normalized() * 1.3 + Vector3(0, 0.1, 0)); for i in 4: await physics_frame
		var dv: Vector3 = st.p + Vector3(0, 0.08, 0) - (pl.global_position + Vector3(0, pl.EYE, 0))
		pl.yaw = atan2(-dv.x, -dv.z); pl.pitch = atan2(dv.y, Vector2(dv.x, dv.z).length()); for i in 3: await physics_frame
		pl.touch._open = true; for i in 4: await physics_frame
		var want_name: String = String(m._catalog()[int(st.idx)].name)
		var good: bool = h.visible and h._trial.contains("trial") and h._trial.contains(want_name)
		print("TRIAL ", st.id, " open=", h.visible, " text=", h._trial)
		if not good: ok = false
		if st.idx == 2:   # take it: the tried phone becomes the player's own, and the choice is saved
			h.take_trial(); for i in 2: await physics_frame
			print("TAKE own=", h.own_id, " ", h.own_name)
			if h.own_name != want_name: ok = false
		h.close(); for i in 2: await physics_frame
	print("TRIAL ", "PASS" if ok else "FAIL")
	quit()
