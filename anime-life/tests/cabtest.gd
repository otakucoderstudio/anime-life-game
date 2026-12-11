extends SceneTree
# Cab controls on the phone's own aspect ratio: the panel must show when the player stands in the cab, every one of the
# ten buttons must be on screen, reachable (nothing drawn over it that takes the tap first) and wired to the train.
var m
var t
var p
var cab
var tc
var fails := 0
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	root.size = Vector2i(1612, 720)
	await _w(12)
	t = m.train; p = m.player; cab = m.train_cab; tc = m.get_node_or_null("Touch")
	p.teleport(t._cars[0].to_global(Vector3(0.0, 1.20, -8.0)))
	await _w(10)
	print("CT before riding: in_cab=%s local=%s" % [str(cab.in_cab()), str(t._cars[0].to_local(p.global_position))])
	t._riding = true; t._ride_car = 0
	await _w(8)
	# riding moves him to the boarding spot, so walk into the cab the way he would: put him back in the cab zone
	p.teleport(t._cars[0].to_global(Vector3(0.0, 1.20, -8.0)))
	await _w(8)
	print("CT in the cab while riding: in_cab=%s local=%s" % [str(cab.in_cab()), str(t._cars[0].to_local(p.global_position))])
	var vp: Vector2 = root.get_viewport().get_visible_rect().size
	_ck("panel shows in the cab", cab.active and cab.panel.visible, "active=%s panel=%s vp=%s" % [str(cab.active), str(cab.panel.visible), str(vp)])
	_ck("cab layer above the touch layer", cab.layer > tc.layer, "cab=%d touch=%d" % [cab.layer, tc.layer])
	var prompt: Control = tc.get("obtn")
	tc.show_open("Get off at the next stop")   # the prompt the player sees in the cab while riding
	await _w(3)
	_ck("interact prompt is showing", prompt != null and prompt.visible, "visible=%s rect=%s" % [str(prompt != null and prompt.visible), str(prompt.get_global_rect() if prompt != null else Rect2())])
	var screen := Rect2(Vector2.ZERO, vp)
	var wired := 0
	for b in cab._btns:
		var r: Rect2 = b.get_global_rect()
		var on_screen: bool = screen.encloses(r)
		var under_prompt: bool = prompt != null and prompt.visible and prompt.get_global_rect().intersects(r)
		var conns: int = b.toggled.get_connections().size() if b.toggle_mode else b.pressed.get_connections().size()
		if conns > 0: wired += 1
		_ck("  %s reachable" % b.name, on_screen and not under_prompt and conns > 0,
			"rect=%s on_screen=%s under_prompt=%s connections=%d" % [str(r), str(on_screen), str(under_prompt), conns])
	var couple: Node = cab._btns[8]
	var mapb: Node = cab._btns[9]
	_ck("couple and map clear of the prompt",
		not prompt.get_global_rect().intersects(couple.get_global_rect()) and not prompt.get_global_rect().intersects(mapb.get_global_rect()),
		"prompt=%s couple=%s map=%s" % [str(prompt.get_global_rect()), str(couple.get_global_rect()), str(mapb.get_global_rect())])
	var ebb: Node = cab._btns[3]
	var eb0: bool = t.eb
	ebb.toggled.emit(not eb0)
	await _w(2)
	_ck("emergency brake latches from the button", t.eb != eb0, "before=%s after=%s" % [str(eb0), str(t.eb)])
	ebb.toggled.emit(eb0)
	await _w(2)
	var n0: int = t._cars.size()
	cab._btns[7].pressed.emit()
	await _w(3)
	_ck("uncouple drops a car", t._cars.size() == n0 - 1, "before=%d after=%d" % [n0, t._cars.size()])
	print("CT %d checks failed" % fails)
	quit()
func _ck(name: String, ok: bool, detail: String) -> void:
	if not ok: fails += 1
	print("CT %-44s %s  %s" % [name, "PASS" if ok else "FAIL", detail])
