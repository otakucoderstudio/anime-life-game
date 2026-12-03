extends SceneTree
# shared bus: a friend driving moves our copy of the bus, and boarding still works while they drive
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var bus = m.bus
	var pl = m.player
	print("NB bus ", bus.name, " state ", bus.state)
	net.on = true; net.role = "host"
	var target: Vector3 = bus.global_position + Vector3(6, 0, -4)
	net.ride = {"BusEnter": {2: 0}}
	net.cars = {"BusEnter": [target, 0.9]}
	for i in 40: await process_frame
	var d: float = bus.global_position.distance_to(target)
	var dy: float = absf(wrapf(bus.rotation.y - 0.9, -PI, -PI))
	print("NB bus follows: dist ", snappedf(d, 0.01), " yaw err ", snappedf(absf(wrapf(bus.rotation.y - 0.9, -PI, PI)), 0.01))
	var ok: bool = d < 0.6 and absf(wrapf(bus.rotation.y - 0.9, -PI, PI)) < 0.1
	# the doors are still reachable: standing at a door while a friend drives offers Board bus
	var dw: Vector3 = bus.door_world(0)
	pl.teleport(Vector3(dw.x + 0.8, 0.35, dw.z))
	for i in 6: await process_frame
	print("NB board prompt ", m.hud_btn_text() if m.has_method("hud_btn_text") else "(n/a)")
	# we take a passenger seat: we sit inside and the ride list has us
	net.ride = {"BusEnter": {2: 0, 1: 2}}
	for i in 10: await process_frame
	print("NB seat of us ", net.ride_seat("BusEnter", 1), " driver ", net.ride_driver("BusEnter"))
	ok = ok and net.ride_seat("BusEnter", 1) == 2 and net.ride_driver("BusEnter") == 2
	print("NB ", "PASS" if ok else "FAIL")
	quit()
