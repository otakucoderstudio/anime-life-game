extends SceneTree
# shared car: a friend driving moves our copy of the car, we can ride in the passenger seat, and getting out stands us up
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var car = m.car
	var pl = m.player
	print("NR car ", car.name, " state ", car.state, " player y ", snappedf(pl.global_position.y, 0.01))
	net.on = true; net.role = "host"
	# a friend (peer 2) drives the car somewhere 8 m away, facing 0.7 rad
	var target: Vector3 = pl.global_position + Vector3(0, 0, -8)
	net.ride = {"CarDrive": {2: 0}}
	net.cars = {"CarDrive": [target, 0.7]}
	for i in 40: await process_frame
	var d: float = car.global_position.distance_to(target)
	var dy: float = absf(wrapf(car.rotation.y - 0.7, -PI, PI))
	print("NR car follows: dist ", snappedf(d, 0.01), " yaw err ", snappedf(dy, 0.01))
	var ok: bool = d < 0.6 and dy < 0.1
	# we take the passenger seat: the body and the camera sit in the car, our own input is off
	net.ride = {"CarDrive": {2: 0, 1: 1}}
	for i in 20: await process_frame
	var eye: Vector3 = car.to_global(car.PASS) + Vector3(0, 0.62, 0)
	var dc: float = pl.cam.global_position.distance_to(eye)
	print("NR riding ", car.riding, " ctl ", pl.ctl, " camera off seat ", snappedf(dc, 0.01))
	ok = ok and car.riding and pl.ctl and dc < 0.35
	# the friend stops driving: we stand next to the car with control back
	net.ride = {"CarDrive": {}}
	for i in 10: await process_frame
	print("NR after: riding ", car.riding, " ctl ", pl.ctl, " y ", snappedf(pl.global_position.y, 0.01))
	ok = ok and not car.riding and not pl.ctl
	print("NR ", "PASS" if ok else "FAIL")
	quit()
