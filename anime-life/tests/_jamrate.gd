# HOW OFTEN DOES THE DOORWAY JAM, at which lateral offsets? Ten identical pushes per offset, one scene load.
#   LOT=G2 xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_jamrate.gd
extends SceneTree
var LOT := "G2"
const FRAMES := 95
var m
var p
var dr := {}

func _push(lateral: float) -> Dictionary:
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var ret := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
	var outward: Vector3 = (ret - door).normalized()
	var tangent := Vector3(-outward.z, 0.0, outward.x)
	var base := ret + tangent * lateral + Vector3(0, 0.1, 0)
	p.teleport(base)
	for i: int in 6: await process_frame
	var aim := door + tangent * lateral
	var d: Vector3 = aim - Vector3(base.x, 0.0, base.z)
	p.yaw = atan2(-d.x, -d.z)
	Input.action_press("ui_up")
	var zmax := -1e9
	for i: int in FRAMES:
		await physics_frame
		zmax = maxf(zmax, p.global_position.z)
	Input.action_release("ui_up")
	var contacts := []
	for k in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(k)
		var col: Object = c.get_collider()
		contacts.append("%s n(%.2f,%.2f,%.2f) at(%.3f,%.3f,%.3f)" % [String((col as Node).name) if col is Node else "null", c.get_normal().x, c.get_normal().y, c.get_normal().z, c.get_position().x, c.get_position().y, c.get_position().z])
	return {"through": zmax > door.z + 0.60, "zmax": zmax, "feet": p.global_position.y, "contacts": contacts}

func _initialize() -> void:
	var ptps := OS.get_environment("PTPS")
	if ptps != "": Engine.physics_ticks_per_second = int(ptps); print("JAM physics ticks %s" % ptps)
	var e := OS.get_environment("LOT")
	if e != "": LOT = e
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	p = m.player
	m.set_physics_process(false)
	m.district.leaf_slide(LOT, true)
	for i: int in 30: await process_frame
	for lateral in [0.20, 0.25, 0.30, 0.40, 0.45]:
		var ok := 0
		var first_fail := {}
		for r in 10:
			var res: Dictionary = await _push(lateral)
			if res.through: ok += 1
			elif first_fail.is_empty(): first_fail = res
		var line := "JAM %s lateral %.2f: %d/10 through" % [LOT, lateral, ok]
		if not first_fail.is_empty():
			line += " | first failure zmax %.4f feet %.4f | %s" % [first_fail.zmax, first_fail.feet, str(first_fail.contacts)]
		print(line)
	quit(0)
