extends SceneTree
# a passenger must stay in the seat while the vehicle moves fast (10 packets a second, up to 1.6 m between them)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var car = m.car; var bus = m.bus; var pl = m.player
	net.on = true; net.role = "host"
	# car: we ride in the passenger seat while peer 2 drives away at speed
	var p0: Vector3 = pl.global_position
	net.ride = {"CarDrive": {2: 0, 1: 1}}
	net.cars = {"CarDrive": [p0, 0.0]}
	for i in 20: await process_frame
	var worst_car := 0.0
	var cs: Vector3 = p0
	for i in 60:
		cs += Vector3(0, 0, -1.6)   # 16 m/s, one packet per frame
		net.cars["CarDrive"] = [cs, 0.0]
		await process_frame
		var eye: Vector3 = car.to_global(car.PASS) + Vector3(0, 0.62, 0)
		worst_car = maxf(worst_car, pl.cam.global_position.distance_to(eye))
	print("SP car riding ", car.riding, " worst seat gap ", snappedf(worst_car, 0.01))
	var ok: bool = car.riding and worst_car < 0.9
	net.ride = {"CarDrive": {}}
	for i in 6: await process_frame
	print("SP car after: riding ", car.riding, " ctl ", pl.ctl)
	ok = ok and not car.riding and not pl.ctl
	# bus: same, sitting in a passenger seat while peer 2 drives the bus
	pl.teleport(bus.global_position + Vector3(3, 0.35, 0))
	for i in 4: await process_frame
	bus._start_sit(pl, 1)
	for i in 20: await process_frame
	net.ride = {"BusEnter": {2: 0, 1: 2}}
	net.cars["BusEnter"] = [bus.global_position, 0.0]
	var worst_bus := 0.0
	var bs: Vector3 = bus.global_position
	for i in 60:
		bs += Vector3(0, 0, -1.1)   # 11 m/s
		net.cars["BusEnter"] = [bs, 0.0]
		await process_frame
		worst_bus = maxf(worst_bus, pl.cam.global_position.distance_to(bus.to_global(bus.sit_loc)))
	print("SP bus state ", bus.state, " worst seat gap ", snappedf(worst_bus, 0.01))
	ok = ok and bus.state == "seated" and worst_bus < 0.9
	print("SP ", "PASS" if ok else "FAIL")
	quit()
