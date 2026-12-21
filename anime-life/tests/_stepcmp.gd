# ONE RISER, TWO HOUSES, THE SAME FIVE MEASUREMENTS. H5 stops at the top of its first flight where H2 walks the same
# 0.195 riser onto a landing at the same 1.8200. This runs the identical sequence in each room so the answer is which
# house is telling the controller something wrong, rather than which one was walked first.
#   AL_ROOM=et_house_2_int|et_house_5_int xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 \
#       --disable-render-loop -s tests/_stepcmp.gd
extends SceneTree
const P := {
	"et_house_2_int": {"top": Vector3(1.40, 1.70, -0.10), "land": Vector3(1.60, 1.95, -0.75)},
	"et_house_5_int": {"top": Vector3(1.4944, 1.70, 0.05), "land": Vector3(1.4944, 1.95, -0.45)},
}
func _initialize() -> void:
	var room: String = OS.get_environment("AL_ROOM")
	if room == "": room = "et_house_2_int"
	var pts: Dictionary = P[room]
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter(room, Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	if m.interior == null:
		print("CMP %s interior never built" % room); quit(1); return
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	# A. what the landing's own top surface is
	p.teleport(org + (pts["land"] as Vector3))
	p.yaw = PI
	for i: int in 40: await physics_frame
	var gl: Vector3 = iv.to_local(p.global_position)
	print("CMP %s A landing settles at y %.4f (x %.4f z %.4f) floor %s" % [room, gl.y, gl.x, gl.z, str(p.is_on_floor())])
	# C. DOWN: from the landing, walk down the flight
	var y0: float = gl.y
	# yaw PI faces +z, which is DOWN this flight in both houses, so forward (ui_up) is the descending direction
	Input.action_press("ui_up")
	for k: int in 80: await physics_frame
	Input.action_release("ui_up")
	var gd: Vector3 = iv.to_local(p.global_position)
	print("CMP %s C down from %.4f to %.4f (z %.4f -> %.4f) %s" % [room, y0, gd.y, gl.z, gd.z, "DESCENDED" if gd.y < y0 - 0.05 else "STUCK ON THE LANDING"])
	# B/D/E. at the top tread: the up step, what the controller derives, and whether its sweep agrees with its travel
	p.teleport(org + (pts["top"] as Vector3))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	var gt: Vector3 = iv.to_local(p.global_position)
	var push := Vector3(p._h.x, 0.0, p._h.y)
	if push.length() < 0.001: push = Vector3(p.velocity.x, 0, p.velocity.z) * (1.0 / 60.0)
	var hp: Vector3 = push.normalized() * 0.3 if push.length() > 0.0001 else Vector3.ZERO
	var sweep: float = maxf((Vector3(p.velocity.x, 0, p.velocity.z) * (1.0 / 60.0)).length(), p.ARM_SWEEP)
	var tm: bool = p.test_move(p.global_transform, hp.normalized() * sweep) if hp != Vector3.ZERO else false
	var d = p._derive_step(hp, p.step_max) if hp != Vector3.ZERO else p.STEP_NONE
	var dz: Vector3 = iv.to_local(d) if d != p.STEP_NONE else Vector3(0, 0, 0)
	print("CMP %s D at (%.4f,%.4f,%.4f): sweep %.4f test_move %s _is_step %s derive -> y %.4f (rise %.4f) cap %.4f" % [room, gt.x, gt.y, gt.z, sweep, str(tm), str(p._is_step(hp)) if hp != Vector3.ZERO else "n/a", dz.y, dz.y - gt.y, p.step_max])
	Input.action_press("ui_up")
	for k: int in 40: await physics_frame
	Input.action_release("ui_up")
	var gu: Vector3 = iv.to_local(p.global_position)
	var nc: int = p.get_slide_collision_count()
	var cols := []
	for ci in nc:
		var c: KinematicCollision3D = p.get_slide_collision(ci)
		if c != null:
			cols.append("%s n%s" % [str(c.get_collider().name if c.get_collider() != null else "?"), str(c.get_normal().snapped(Vector3(0.01,0.01,0.01)))])
	print("CMP %s collisions at the stuck point: %d %s" % [room, nc, str(cols)])
	print("CMP %s B up from %.4f to %.4f (z %.4f -> %.4f) travelled %.4f reason '%s' lifts %d %s" % [room, gt.y, gu.y, gt.z, gu.z, Vector2(gu.x - gt.x, gu.z - gt.z).length(), str(p._dest_reason), int(p._lifts), "STEPPED" if gu.y > gt.y + 0.05 else "STUCK"])
	quit(0)
