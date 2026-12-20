# A PLAYER WHO IS BAD AT THE LOOP. The states a real player reaches in the first ten minutes and that the buy and wallet tests
# never touched: the job running out while they are inside a building, a late package at the counter, taking the job twice,
# closing the app mid-delivery and coming back, the clock going past midnight under a running job, and a second delivery.
extends SceneTree

func _initialize() -> void:
	# C FIRST, before any main exists: a save written mid-delivery, at an hour already past its deadline.
	var sv = load("res://world/save.gd").new()
	root.add_child(sv)
	print("BAD C write=%s" % str(sv.write({"balance": 850, "owned": [], "hour": 10.0, "room": "", "yaw": 0.0,
		"mission": {"state": "carrying", "deadline": 9.5}})))
	sv.queue_free()

	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var ms = m.mission
	var dn = m.daynight
	var cafe_node = ms._marks["cafe"]["node"] if ms._marks.has("cafe") else null
	var at_cafe := func() -> bool:
		if cafe_node == null: return false
		return m.mapfly.targets.any(func(t): return t.get("node") == cafe_node)

	# C. BACK FROM A SAVE WHOSE DEADLINE IS ALREADY BEHIND THE CLOCK.
	print("BAD C state=%s hour=%.2f balance=%d note_on=%s note='%s' marker_cafe=%s" % [
		ms.state, float(dn.hour), ms.balance, str(ms.note > 0.0), ms.note_text, str(at_cafe.call())])

	# A. THE CLOCK RUNS OUT WHILE THE PLAYER IS INSIDE A BUILDING, AND THE JOB LINE SAYS SO WHERE THEY ARE.
	m.enter("bakery", m.player.global_position)
	for i: int in 10: await process_frame
	var inside: bool = m.inside_kind == "bakery"
	ms.state = "carrying"; ms.deadline = float(dn.hour) + 0.05
	dn.hour_seconds = 0.5          # 0.05 game hours = 25 ms, so the countdown can actually run out inside a test
	var t0: int = Time.get_ticks_msec()
	while ms.state == "carrying" and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	print("BAD A inside=%s state=%s after=%dms hud=%s note_on=%s note='%s' marker_cafe=%s" % [
		str(inside), ms.state, Time.get_ticks_msec() - t0, str(ms.hud.visible), str(ms.note > 0.0), ms.note_text,
		str(at_cafe.call())])
	dn.hour_seconds = 60.0

	# A2. THE SAME AT THE COUNTER: a package handed over after the clock has run out pays nothing.
	m.enter("konbini", m.player.global_position)
	for i: int in 10: await process_frame
	var bal0: int = ms.balance
	ms.state = "carrying"; ms.deadline = float(dn.hour) - 0.5
	for i: int in 4: await process_frame
	var st_late: String = ms.state
	ms._at_end()
	print("BAD A2 state=%s after_late_talk=%s balance %d->%d paid=%s" % [
		st_late, ms.state, bal0, ms.balance, str(bal0 != ms.balance)])

	# B. THE JOB TAKEN TWICE: the second word must not reset the clock and hand out a fresh three hours.
	dn.hour = 12.0
	ms.state = "idle"; ms.deadline = 0.0
	ms._at_start()
	var d1: float = ms.deadline
	ms._at_start()
	print("BAD B first deadline=%.3f second state=%s deadline=%.3f unchanged=%s" % [
		d1, ms.state, ms.deadline, str(is_equal_approx(d1, ms.deadline))])

	# D. MIDNIGHT UNDER A RUNNING JOB: 22:00 plus three hours is a deadline of 25:00, and the clock reads 0.5 half an hour later.
	dn.hour = 22.0
	ms.state = "idle"; ms.deadline = 0.0
	ms._at_start()
	var d2: float = ms.deadline
	dn.hour = 23.5
	var l1: float = ms._left()
	dn.hour = 0.5
	var l2: float = ms._left()
	var old_l2: float = maxf(0.0, d2 - float(dn.hour))
	dn.hour = 1.5
	var l3: float = ms._left()
	print("BAD D deadline=%.2f 23:30 left=%.2f | 00:30 left=%.2f (deadline-hour gave %.2f) | 01:30 left=%.2f" % [
		d2, l1, l2, old_l2, l3])

	# E. A SECOND DELIVERY: a finished job must not end the work for the rest of the save.
	dn.hour = 12.0
	ms.state = "delivered"
	ms._at_start()
	print("BAD E from delivered -> state=%s deadline=%.2f (hour+3=%.2f)" % [ms.state, ms.deadline, float(dn.hour) + 3.0])

	# F. A REFUSED PURCHASE HAS TO BE VISIBLE AT THE PHONE SHOP, WHERE THE CAFE KEEPER IS NOT STANDING.
	ms.balance = 0; ms.note = 0.0
	var p: Dictionary = m._catalog()[0]
	var bought: bool = ms.buy(p)
	for i: int in 2: await process_frame
	print("BAD F buy with 0 -> %s hud=%s text='%s'" % [str(bought), str(ms.hud.visible), ms.hud.text])
	quit(0)
