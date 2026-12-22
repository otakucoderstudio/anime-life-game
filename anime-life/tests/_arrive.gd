# WHEN WOULD (b) FIRE? Read-only. For every frame of a climb, this asks the exact question (b) asks - is the body
# standing on a floor whose own contact point is at the height it is climbing to - and prints the frame, the body's
# height against that target, and whether the body moved vertically that frame. A condition that fires while the body
# is still rising is a condition that ends the climb early, and the dy column is what says so.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_arrive.gd
extends SceneTree
func _route(room: String) -> Array:
	var f := FileAccess.open("res://data/east_town_v293/%s.json" % room, FileAccess.READ)
	if f == null: return []
	var d = JSON.parse_string(f.get_as_text())
	var out := []
	for s in d[room]["clear_path"]["route"]["samples"]:
		out.append(Vector3(float(s["x"]), float(s["y"]), float(s["z"])))
	return out
func _enter(m, room: String) -> bool:
	m.enter(room, Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	return m.interior != null
# The floor contact the body is standing on: the one whose normal is the floor normal, the same rule _derive_step uses.
func _floor_contact_y(p) -> float:
	if not p.is_on_floor(): return NAN
	var fn: Vector3 = p.get_floor_normal()
	for i in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(i)
		if c.get_normal().dot(fn) > 0.99: return c.get_position().y
	return NAN
func _walk(p, iv: Node3D, tag: String, frames: int) -> void:
	var prev_y: float = p.global_position.y
	var fired := 0
	Input.action_press("ui_up")
	for k: int in frames:
		await physics_frame
		var y: float = p.global_position.y
		var dy: float = y - prev_y
		prev_y = y
		if p._climbing:
			var target: float = float(p._climb_y0) + float(p._climb_rise)
			var cy: float = _floor_contact_y(p)
			var g: Vector3 = iv.to_local(p.global_position)
			if not is_nan(cy) and cy >= target:
				fired += 1
				print("%s f%03d (b) WOULD FIRE: contact y %.4f >= target %.4f, body y %.4f (%.4f below), dy %+.4f, ticks %d" % [
					tag, k, cy, target, g.y, target - g.y, dy, int(p._climb_ticks)])
	Input.action_release("ui_up")
	print("%s END frames where (b) fires: %d, end y %.4f" % [tag, fired, iv.to_local(p.global_position).y])
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	if not await _enter(m, "et_house_2_int"):
		print("ARRIVE H2 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	p.teleport(org + Vector3(1.40, 1.66, 0.30))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	await _walk(p, iv, "H2", 90)
	m.exit_interior()
	for i: int in 20: await process_frame
	if not await _enter(m, "et_house_1_int"):
		print("ARRIVE H1 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	var S := _route("et_house_1_int")
	var i5 := -1
	for k in S.size():
		if absf(S[k].y - 0.65) < 0.02: i5 = k; break
	p.teleport(org + S[i5] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
	for i: int in 25: await physics_frame
	await _walk(p, iv, "H1", 150)
	quit(0)
