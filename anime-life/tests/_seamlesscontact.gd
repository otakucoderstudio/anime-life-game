# WALK IN AND, IF THE BODY STOPS, SAY EXACTLY WHAT IT IS TOUCHING.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_seamlesscontact.gd
# Shipping scene, shipping player, input only. Nothing is teleported into the room.
extends SceneTree
# LOT can be overridden for the rollout: LOT=G3 godot ... -s this.gd
var LOT := "G2"

func _dump(p, m, tag: String) -> void:
	var lp: Vector3 = (m.interior.to_local(p.global_position) if m.interior != null else Vector3.ZERO)
	print("CONTACT %s world (%.4f, %.4f, %.4f) room-local (%.4f, %.4f, %.4f) vel (%.4f, %.4f, %.4f) input %s on_floor %s floor_n %s" % [
		tag, p.global_position.x, p.global_position.y, p.global_position.z,
		lp.x, lp.y, lp.z, p.velocity.x, p.velocity.y, p.velocity.z, str(p.input_dir()), str(p.is_on_floor()), str(p.get_floor_normal())])
	print("CONTACT %s slide_collisions %d safe_margin %.4f floor_snap %.4f floor_max_angle %.1f" % [tag, p.get_slide_collision_count(), p.safe_margin, p.floor_snap_length, rad_to_deg(p.floor_max_angle)])
	for i in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(i)
		var col: Object = c.get_collider()
		var path := "null"
		var shp := "?"
		if col is Node: path = String((col as Node).get_path())
		if col is CollisionObject3D:
			var co := col as CollisionObject3D
			var si: int = c.get_collider_shape_index()
			var owner_node: Node = co.shape_owner_get_owner(co.shape_find_owner(si)) if si >= 0 else null
			if owner_node is CollisionShape3D and (owner_node as CollisionShape3D).shape != null:
				shp = (owner_node as CollisionShape3D).shape.get_class() + " " + str((owner_node as CollisionShape3D).shape)
		print("CONTACT %s  [%d] collider %s shape %s normal (%.4f, %.4f, %.4f) at (%.4f, %.4f, %.4f) travel %.4f" % [
			tag, i, path, shp, c.get_normal().x, c.get_normal().y, c.get_normal().z,
			c.get_position().x, c.get_position().y, c.get_position().z, c.get_travel().length()])

func _initialize() -> void:
	var e := OS.get_environment("LOT")
	if e != "": LOT = e
	var ptps := OS.get_environment("PTPS")
	if ptps != "": Engine.physics_ticks_per_second = int(ptps); print("CONTACT physics ticks set to %s" % ptps)
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	var dr := {}
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	if dr.is_empty(): print("CONTACT lot %s has no door" % LOT); quit(1); return
	var p = m.player
	var ret := Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2]))
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	p.teleport(ret)
	for i: int in 10: await process_frame
	var to_door: Vector3 = (door - ret)
	p.yaw = atan2(-to_door.x, -to_door.z)
	print("CONTACT threshold %.4f door (%.3f, %.3f) start (%.3f, %.3f, %.3f)" % [float(dr.get("threshold", 0.0)), door.x, door.z, ret.x, ret.y, ret.z])
	Input.action_press("ui_up")
	var last_z := 1e9; var still := 0; var f := 0
	var last_y: float = p.global_position.y; var max_dy := 0.0; var max_dy_f := 0; var cross_f := -1
	var max_rise := 0.0; var max_rise_f := 0; var climb := 0.0; var y_start: float = p.global_position.y; var y_top := 0.0
	while f < 1500:
		await physics_frame
		f += 1
		var z: float = p.global_position.z
		var prev_y: float = last_y
		var dy: float = absf(p.global_position.y - prev_y); last_y = p.global_position.y
		if dy > max_dy: max_dy = dy; max_dy_f = f
		var rise: float = p.global_position.y - prev_y
		if rise > 0.0:
			climb += rise
			if rise > max_rise: max_rise = rise; max_rise_f = f
		if cross_f < 0 and m.interior != null and m.interior.to_local(p.global_position).z > -2.50:
			cross_f = f
			y_top = p.global_position.y
		if f <= 12 or (m.interior != null and f % 6 == 0):
			var lp0: Vector3 = (m.interior.to_local(p.global_position) if m.interior != null else Vector3.ZERO)
			print("CONTACT f%03d world (%.4f, %.4f, %.4f) room %s local (%.4f, %.4f, %.4f)" % [f, p.global_position.x, p.global_position.y, p.global_position.z, ("yes" if m.interior != null else "no "), lp0.x, lp0.y, lp0.z])
		if absf(z - last_z) < 0.0005:
			still += 1
			if still == 20:
				_dump(p, m, "STOPPED@f%d" % f)
				break
		else:
			still = 0
		last_z = z
	Input.action_release("ui_up")
	print("CONTACT VERTICAL max per-frame |dy| %.4f at f%d; first room-local z > -2.50 at f%d" % [max_dy, max_dy_f, cross_f])
	print("CONTACT STOOP risers 3 of 0.1667 (sum 0.5000) | largest single-frame RISE %.4f at f%d | total climb %.4f | feet at the threshold %.4f from %.4f" % [max_rise, max_rise_f, climb, y_top, y_start])
	quit(0)
