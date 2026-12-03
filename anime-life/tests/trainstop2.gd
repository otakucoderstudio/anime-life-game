extends SceneTree
# v7 four-car set: stop alignment (flush to the deck's south edge, overhang north), selective doors,
# consist length, and the audio hooks.
func _init() -> void:
	var ok := true
	var t: Node3D = preload("res://world/train.gd").new()
	root.add_child(t)
	t.cfg = {"x": 0.0, "path": [[-18.2, -5.55], [12.0, -5.55], [47.0, -5.55], [150.5, -5.55]], "stop": 29.0, "gate_z": [], "deck": [11.0, 47.0], "stop_bias": -14.6}
	t.build()
	print("XX cars=", t._cars.size(), " span=", snappedf(t.span(), 0.01), " car_len=", t.car_len, " gap=", t.car_gap)
	ok = ok and t._cars.size() == 4 and absf(t.span() - 65.2) < 0.001

	for d in [-1.0, 1.0]:
		t.dir = d
		t.z = 29.0 + d * -70.0
		t._seq = []
		t._armed = true
		t.phase = "run"
		var guard := 0
		while t.phase == "run" and guard < 6000:
			t.step(0.05); guard += 1
		var lo: float = minf(t.z, t.z - t.dir * t.span())
		var hi: float = maxf(t.z, t.z - t.dir * t.span())
		t._set_doors(true)
		var at := []
		for i in t._cars.size():
			if t.car_at_deck(i): at.append(i)
		print("XX south dir=", d, " set=[", snappedf(lo, 0.01), ",", snappedf(hi, 0.01), "] at_deck=", at, " doors=", t.car_doors)
		ok = ok and absf(lo + 18.2) < 0.01 and absf(hi - 47.0) < 0.01
		ok = ok and at.size() == 2
		# every open car is at the deck, every off-platform car is shut
		for i in t._cars.size():
			ok = ok and t.car_doors[i] == t.car_at_deck(i)

	var n: Node3D = preload("res://world/train.gd").new()
	root.add_child(n)
	n.cfg = {"x": 18.0, "path": [[-112.0, -5.55], [-46.5, -5.55]], "stop": -67.0, "gate_z": [], "deck": [-85.0, -49.0], "stop_bias": -12.4}
	n.build()
	for d in [-1.0, 1.0]:
		n.dir = d
		n.z = -67.0 + d * 70.0
		n._seq = []
		n._armed = true
		n.phase = "run"
		var guard := 0
		while n.phase == "run" and guard < 6000:
			n.step(0.05); guard += 1
		var lo: float = minf(n.z, n.z - n.dir * n.span())
		var hi: float = maxf(n.z, n.z - n.dir * n.span())
		var at := []
		for i in n._cars.size():
			if n.car_at_deck(i): at.append(i)
		print("XX north dir=", d, " set=[", snappedf(lo, 0.01), ",", snappedf(hi, 0.01), "] at_deck=", at)
		ok = ok and absf(lo + 112.0) < 0.01 and absf(hi + 46.8) < 0.01
		ok = ok and at.size() == 2

	print("XX chime=", t._chime_p != null and t._chime_p.stream != null, " horn=", t._horn_p != null and t._horn_p.stream != null)
	ok = ok and t._chime_p != null and t._chime_p.stream != null
	ok = ok and t._horn_p != null and t._horn_p.stream != null
	t.horn()
	ok = ok and t.horns == 1

	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
