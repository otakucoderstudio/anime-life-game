extends SceneTree
# THE WALK DECIDES, NOT THE BOX LIST. Player capsule walked straight at the sofa's front face and at the side table,
# three lanes each. Per walk: start, where it stopped, how far it travelled, and which of her boxes is at the stop point.
var m: Node
var pl: CharacterBody3D
var org: Vector3
var boxes: Array = []

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 40: await physics_frame
	pl = m.player
	org = m.interior.global_position
	var spec: Dictionary = m.interior_specs["et_house_1_int"]
	for b in spec.get("boxes", []):
		var c: Array = b.center; var s: Array = b.size
		boxes.append([String(b.get("id", "?")), float(c[0]), float(c[2]), float(c[0]) - float(s[0]) * 0.5, float(c[0]) + float(s[0]) * 0.5, float(c[2]) - float(s[2]) * 0.5, float(c[2]) + float(s[2]) * 0.5, float(c[1]) + float(s[1]) * 0.5])
	print("SOFA cyan extent x[-1.40..0.92] z[-1.63..0.33]; side table x[-2.72..-2.09] z[0.42..1.04]")
	for lane in [-1.20, -0.30, 0.50]:
		await _walk("sofa x=%.2f" % lane, Vector3(lane, 0.30, 1.10), 0.0, -1.0)
	for lane in [-2.60, -2.40, -2.20]:
		await _walk("table x=%.2f" % lane, Vector3(lane, 0.30, 1.80), 0.0, -1.0)
	quit()

func _walk(nm: String, start: Vector3, dx: float, dz: float):
	pl.teleport(org + start)
	pl.yaw = atan2(-dx, -dz)
	for i in 12: await physics_frame
	var p0: Vector3 = pl.global_position
	Input.action_press("ui_up")
	for i in 110: await physics_frame
	Input.action_release("ui_up")
	for i in 4: await physics_frame
	var p1: Vector3 = pl.global_position
	var d := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	var near := ""
	var near_top := 0.0
	for b in boxes:
		var lx: float = p1.x - org.x; var lz: float = p1.z - org.z
		if lx > b[3] - 0.45 and lx < b[4] + 0.45 and lz > b[5] - 0.45 and lz < b[6] + 0.45:
			if b[7] > near_top: near_top = b[7]; near = b[0]
	print("WALK %-14s start=(%.2f,%.2f) end=(%.2f,%.2f) travelled=%.2fm box=%s top=%.2f" % [nm, p0.x - org.x, p0.z - org.z, p1.x - org.x, p1.z - org.z, d, near, near_top])
