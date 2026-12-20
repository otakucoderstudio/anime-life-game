# PEOPLE NOTICE THE PHONE. A keeper says one line the first time they speak to the player after an upgrade, and never again for
# the same phone; the phone shop's clerk reacts to what is in the player's pocket. Bought through the real shop path, so the
# tier comes from the catalogue price the wallet actually paid.
extends SceneTree

func _bubble(ms, kind: String) -> String:
	if not ms.keepers.has(kind): return "<no keeper>"
	return String(ms.keepers[kind]["bubble"].text).replace("\n", " | ")

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var ms = m.mission
	var ph = m.mapfly.phone
	var cheap: Dictionary = {}
	var mid: Dictionary = {}
	var dear: Dictionary = {}
	for p in m._catalog():
		match String(p.get("id", "")):
			"phone_11": cheap = p
			"phone_04": mid = p
			"phone_06": dear = p
	print("NOTICE start tier=%d own='%s' balance=%d" % [ms._phone_tier(), String(ph.own_id), ms.balance])

	# BEFORE ANY PHONE: the cafe keeper talks about the job and says nothing about a phone.
	m.enter("cafe", Vector3(9.6, 0.1, -4.0))
	for i: int in 12: await process_frame
	ms._at_start()
	print("NOTICE tier0 cafe: %s" % _bubble(ms, "cafe"))

	# THE CHEAPEST PHONE, bought the way the shop sells it.
	ms.balance = 400000
	m.phone_host_try(cheap); ph.take_trial()
	print("NOTICE bought %s balance=%d tier=%d" % [String(ph.own_id), ms.balance, ms._phone_tier()])
	ms._at_start()
	print("NOTICE tier1 cafe: %s" % _bubble(ms, "cafe"))
	ms._at_start()
	print("NOTICE tier1 cafe again (must not repeat): %s" % _bubble(ms, "cafe"))

	# A MID-RANGE PHONE, then the konbini keeper.
	m.phone_host_try(mid); ph.take_trial()
	print("NOTICE bought %s balance=%d tier=%d" % [String(ph.own_id), ms.balance, ms._phone_tier()])
	m.enter("konbini", Vector3(-8.3, 0.0, -18.0))
	for i: int in 12: await process_frame
	ms._at_end()
	print("NOTICE tier2 konbini: %s" % _bubble(ms, "konbini"))

	# THE FLAGSHIP FOLD, and the phone shop's own clerk.
	m.phone_host_try(dear); ph.take_trial()
	print("NOTICE bought %s balance=%d tier=%d" % [String(ph.own_id), ms.balance, ms._phone_tier()])
	m.enter("phone", Vector3(0.0, 0.0, 0.0))
	for i: int in 12: await process_frame
	var shop_has: bool = ms.keepers.has("phone")
	print("NOTICE shop tier=%d noticed=%s" % [ms._phone_tier(), str(ms.noticed)])
	if shop_has: ms._at_shop()
	print("NOTICE shop keeper=%s line=%s" % [str(shop_has), _bubble(ms, "phone")])

	# THE NOTICE IS IN THE SAVE. Written on the next save, and read back through the same function the loader uses.
	m.save_now("notice test")
	var saved: Dictionary = m.save_file.read()
	print("NOTICE saved noticed=%s" % str(saved.get("noticed", {})))
	ms.noticed = {}
	m._apply_save(saved)
	print("NOTICE restored noticed=%s" % str(ms.noticed))
	quit(0)
