# GENERATED FOUR-HOUSE SPAWN CHECK: enter each east-town interior the way the game does, stand on the spawn,
# and require that he is on the floor at the house's own height and can walk away from the door.
extends SceneTree
const KITS := ["et_house_1_int", "et_house_2_int", "et_house_4_int", "et_house_5_int"]
const KITKEY := {"et_house_1_int": 0, "et_house_2_int": 1, "et_house_4_int": 3, "et_house_5_int": 4}
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i: int in 40: await process_frame
	m._fading = true
	for c in m.get_children():
		if c is CanvasLayer: c.visible = false
	var fails := 0
	for k: String in KITS:
		m.enter(k, Vector3(0, 0.1, -20))
		for i: int in 60: await physics_frame
		var p = m.player
		var iv: Node3D = m.interior
		if iv == null:
			print("S4 %s FAIL no interior" % k); fails += 1; continue
		var s: Vector3 = iv.to_local(p.global_position)
		var open := "n/a"
		var ff = m.get_node_or_null("FarField")
		var kit_i: int = KITKEY[k]
		if ff != null and ff.has_method("_et_open"):
			open = str(ff._et_open(kit_i))
		var onf: bool = p.is_on_floor()
		var sp3: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		var qd := PhysicsRayQueryParameters3D.create(iv.to_global(s + Vector3(0, 0.05, 0)), iv.to_global(Vector3(s.x, -1.0, s.z)))
		qd.exclude = [p.get_rid()]
		var hd: Dictionary = sp3.intersect_ray(qd)
		var owner_name := "nothing"
		var owner_y := -9.0
		if not hd.is_empty():
			owner_name = str(hd.collider.get_parent().name)
			var hl: Vector3 = iv.to_local(hd.position)
			owner_y = hl.y
		print("S4 %s support: surface y %.4f on %s (spawn feet y %.4f)" % [k, owner_y, owner_name, s.y])
		var y0: float = s.y
		# walk away from the door
		var dir := Vector3.ZERO
		var aim := s + Vector3(0, 0, 1.0)
		Input.action_press("ui_up")
		var ymin := y0
		var ymax := y0
		for i: int in 180:
			var g: Vector3 = iv.to_local(p.global_position)
			var dx: float = aim.x - g.x
			var dz: float = aim.z - g.z
			if Vector2(dx, dz).length() > 0.02: p.yaw = atan2(-dx, -dz)
			await physics_frame
			var f: Vector3 = iv.to_local(p.global_position)
			ymin = minf(ymin, f.y); ymax = maxf(ymax, f.y)
		var e: Vector3 = iv.to_local(p.global_position)
		Input.action_release("ui_up")
		var moved := Vector2(e.x - s.x, e.z - s.z).length()
		var ok := onf and absf(y0 - 0.31) < 0.12 and moved >= 0.10 and (ymax - ymin) < 0.35
		if not ok: fails += 1
		print("S4 %s spawn feet (%.4f,%.4f,%.4f) on_floor %s door_open %s walked %.3f m y range %.4f..%.4f -> %s" % [k, s.x, s.y, s.z, str(onf), open, moved, ymin, ymax, ("PASS" if ok else "FAIL")])
	print("S4 RESULT %d of %d houses pass" % [KITS.size() - fails, KITS.size()])
	quit(0)
