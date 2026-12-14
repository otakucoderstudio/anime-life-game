# A SEAMLESS ROOM HAS TO BE WALKABLE INTO AND THE STREET HAS TO BE SOLID AGAIN ON THE WAY OUT.
# The far field gives every house a solid collision box. Hiding the drawn shell does not touch that box, so before this
# change the box closed the doorway from the inside and a body driven at the open door did not move at all: measured on
# 801d820, it stalled at room-local z -2.7140 for 135 frames, pressed against a box face at room-local z -2.4380.
# Three checks, each a driven walk with the room's own player, never a flag:
#   1 the entry walk, which must get inside and stand on the room's drawn floor at 0.2600
#   2 a negative control: put that lot's box back on and the same walk must be BLOCKED, or this test has no teeth
#   3 the way out, driven, and then a driven walk at the wall from the street, which must stop the body short of the
#     box face - read from the shape's own transform, not from the switch that was set
extends SceneTree
class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	var sitbtn := Button.new()
	var slpbtn := Button.new()
	var vbtn := Button.new()
	var cbtn := Button.new()
	var dncbtn := Button.new()
	var qbtn := Button.new()
	var obtn2 := Button.new()
	var hint := Label.new()
	var dir := Vector2.ZERO
	var span := 0.0
	var extra := 0.0
	var drv := 0.0
	var phone_host := false
	var _open := false
	var cam_pressed := false
	var dance_pressed := false
	var quality_pressed := false
	var view_pressed := false
	var sit_pressed := false
	var sleep_pressed := false
	func hide_open(_label: String = "") -> void: _open = false
	func show_open(_label: String = "") -> void: _open = true
	func take_open() -> bool: return _open
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false
var m
var stub: Stub
var frames := 0
var fails := 0
func check(ok: bool, msg: String) -> void:
	if ok: print("PASS  " + msg)
	else: fails += 1; print("FAIL  " + msg)
func _process(_d: float) -> bool:
	frames += 1
	if frames > 60000: print("WATCHDOG"); quit(9)
	return false
func support(space: PhysicsDirectSpaceState3D, p: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.30, 0), p + Vector3(0, -0.80, 0))
	var r := space.intersect_ray(q)
	if r.is_empty(): return "NOTHING"
	return String((r.get("collider") as Node).name)
# the far field's box for this lot, found the way a player meets it: its plan footprint holds the lot origin
func lot_box(org: Vector3) -> CollisionShape3D:
	for b in m.far_field.get_children():
		if not (b is StaticBody3D): continue
		for ch in b.get_children():
			if not (ch is CollisionShape3D) or not ((ch as CollisionShape3D).shape is BoxShape3D): continue
			var cs := ch as CollisionShape3D
			var bs := cs.shape as BoxShape3D
			var c: Vector3 = cs.global_position
			if absf(c.x - org.x) <= bs.size.x * 0.5 and absf(c.z - org.z) <= bs.size.z * 0.5 and c.y - bs.size.y * 0.5 <= 1.0 and c.y + bs.size.y * 0.5 >= 1.0:
				return cs
	return null
# how far a point stands outside a box along a unit direction, measured from the box's own transform
func outside_along(cs: CollisionShape3D, dir: Vector3, p: Vector3) -> float:
	var bs := cs.shape as BoxShape3D
	var bx: Vector3 = cs.global_transform.basis.x.normalized()
	var by: Vector3 = cs.global_transform.basis.y.normalized()
	var bz: Vector3 = cs.global_transform.basis.z.normalized()
	var h: float = bs.size.x * 0.5 * absf(dir.dot(bx)) + bs.size.y * 0.5 * absf(dir.dot(by)) + bs.size.z * 0.5 * absf(dir.dot(bz))
	var face: Vector3 = cs.global_position + dir * h
	return (p - face).dot(dir)
func drive(pl, it: Node3D, frames_n: int, inward: bool) -> Vector3:
	stub.move = Vector2(0.0, -1.0 if inward else 1.0)
	var best: Vector3 = it.to_local(pl.global_position)
	for i: int in frames_n:
		await physics_frame
		if not is_instance_valid(it): break
		var lp: Vector3 = it.to_local(pl.global_position)
		if inward:
			if lp.z > best.z: best = lp
		else:
			if lp.z < best.z: best = lp
	stub.move = Vector2.ZERO
	return best
func _initialize() -> void:
	Engine.max_physics_steps_per_frame = 1
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await physics_frame
	var pl = m.player
	stub = Stub.new(); root.add_child(stub); pl.touch = stub
	var dr: Dictionary = {}
	for d in m.doors:
		if String(d.kind) == "et_house_1_int": dr = d
	if dr.is_empty(): print("SEAMLESSENTRY no door for et_house_1_int"); quit(2); return
	var door := Vector3(float(dr.p[0]), 0.10, float(dr.p[2]) + 0.30)
	pl.global_position = door; pl.velocity = Vector3.ZERO
	for i: int in 6: await physics_frame
	m._enter_seamless(dr)
	for i: int in 4: await physics_frame
	var it: Node3D = m.interior
	if it == null: print("SEAMLESSENTRY the room did not build"); quit(3); return
	var org: Vector3 = it.global_position
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	print("SEAMLESSENTRY room %s at %s" % [String(m.inside_kind), str(org)])
	# 2 FIRST, WHILE THE BODY IS STILL OUTSIDE: the control. Box back on, same walk, must be blocked.
	var box := lot_box(org)
	check(box != null, "the far field carries a box for this lot")
	if box != null: m.far_field.shell_solid_at(org, true)
	for i: int in 6: await physics_frame
	var blocked: Vector3 = await drive(pl, it, 140, true)
	print("  control (box ON): furthest room-local z %.4f, y %.4f" % [blocked.z, blocked.y])
	check(blocked.z < -2.30, "CONTROL: with the lot's box back on, the driven walk does NOT get in (reached z %.4f, needs to stay before -2.30)" % blocked.z)
	# 1 THE ENTRY WALK with the change in place.
	if box != null: m.far_field.shell_solid_at(org, false)
	for i: int in 4: await physics_frame
	var inside: Vector3 = await drive(pl, it, 180, true)
	var sup := support(space, pl.global_position)
	print("  entry: furthest room-local z %.4f, y %.4f, on_floor %s, support %s" % [inside.z, inside.y, str(pl.is_on_floor()), sup])
	check(inside.z > -1.00, "the body walks INTO the seamless room (reached room-local z %.4f, needs past -1.00)" % inside.z)
	check(inside.y > 0.25 and inside.y < 0.32, "it stands on the room's drawn floor, not on the shell's threshold (room-local y %.4f, the floor is 0.2600)" % inside.y)
	# 3 THE WAY OUT, driven, then the street.
	var out: Vector3 = await drive(pl, it, 220, false)
	var freed := m.interior == null
	print("  exit: furthest room-local z %.4f, room freed %s, inside_kind '%s'" % [out.z, str(freed), String(m.inside_kind)])
	check(freed, "the body walks OUT and the room is dropped (inside_kind '%s')" % String(m.inside_kind))
	if box != null:
		# THE STREET WALK, at a column with no door in it, so nothing rebuilds the room and the box is the only thing
		# between the body and the inside of the house. Placed on the box's own axes, never on a diagonal guess, and the
		# test is the one a player would feel: does he ever get inside that footprint?
		var bs := box.shape as BoxShape3D
		var bx: Vector3 = box.global_transform.basis.x.normalized()
		var bz: Vector3 = box.global_transform.basis.z.normalized()
		var out_dir: Vector3 = bz * signf((door - box.global_position).dot(bz))
		var start: Vector3 = box.global_position + out_dir * (bs.size.z * 0.5 + 1.20) + bx * 2.00
		start.y = 0.10
		pl.global_position = start; pl.velocity = Vector3.ZERO
		for i: int in 8: await physics_frame
		var start_out: float = outside_along(box, out_dir, pl.global_position)
		stub.move = Vector2(0.0, -1.0)
		var entered := false
		for i: int in 200:
			await physics_frame
			var lp: Vector3 = box.to_local(pl.global_position)
			if absf(lp.x) < bs.size.x * 0.5 - 0.05 and absf(lp.z) < bs.size.z * 0.5 - 0.05 and lp.y > -0.4 and lp.y < bs.size.y:
				entered = true
				break
		stub.move = Vector2.ZERO
		var end_out: float = outside_along(box, out_dir, pl.global_position)
		print("  street walk beside the door: started %.4f m outside the box face, ended %.4f m outside, ever inside %s, inside_kind '%s'" % [start_out, end_out, str(entered), String(m.inside_kind)])
		check(not entered, "STREET: after the way out, the driven walk at the house from the street never gets inside the lot's box (the box is solid again)")
		check(end_out > 0.20, "STREET: and the body is stopped outside the face (%.4f m outside)" % end_out)
		# A room may rebuild if he slides along the wall to the doorway and walks in - that is the door working, not the
		# box failing, so it is printed and not asserted.
	print("SEAMLESSENTRY %d failure(s)" % fails)
	quit(0 if fails == 0 else 1)
