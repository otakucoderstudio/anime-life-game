# IS THE LEAF WHAT BLOCKS? Alternating open and shut, same approach, same lateral, four times, trigger off.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_leafblock.gd
extends SceneTree
# LOT can be overridden for the rollout: LOT=G3 godot ... -s this.gd
var LOT := "G2"
const FRAMES := 170
var m
var p
var dr := {}

func _push(tag: String) -> void:
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var ret := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
	var outward: Vector3 = (ret - door).normalized()
	p.teleport(ret + Vector3(0, 0.1, 0))
	for i: int in 8: await process_frame
	var d: Vector3 = door - ret
	p.yaw = atan2(-d.x, -d.z)
	Input.action_press("ui_up")
	var zmax := -1e9
	var leaf_seen := ""
	for i: int in FRAMES:
		await physics_frame
		zmax = maxf(zmax, p.global_position.z)
		for k in p.get_slide_collision_count():
			var ck: KinematicCollision3D = p.get_slide_collision(k)
			var cok: Object = ck.get_collider()
			if cok is Node and String((cok as Node).name).contains("Leaf") and leaf_seen == "":
				leaf_seen = "frame %d: %s normal (%.3f, %.3f, %.3f) at (%.3f, %.3f, %.3f)" % [i, String((cok as Node).get_path()), ck.get_normal().x, ck.get_normal().y, ck.get_normal().z, ck.get_position().x, ck.get_position().y, ck.get_position().z]
	Input.action_release("ui_up")
	var li: MeshInstance3D = m.district.leaf_slots[LOT]["node"]
	var lb: Node3D = li.get_child(0)
	print("LEAFBLOCK %s leaf collider contact: %s" % [tag, (leaf_seen if leaf_seen != "" else "NEVER")])
	print("LEAFBLOCK %s leaf node x %.4f z %.4f | body x %.4f z %.4f | zmax %.4f feet %.4f | collisions %d" % [tag, li.global_position.x, li.global_position.z, lb.global_position.x, lb.global_position.z, zmax, p.global_position.y, p.get_slide_collision_count()])
	for i in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(i)
		var col: Object = c.get_collider()
		var path := "null"
		if col is Node: path = String((col as Node).get_path())
		print("LEAFBLOCK %s   [%d] %s normal (%.3f, %.3f, %.3f) at (%.3f, %.3f, %.3f)" % [tag, i, path, c.get_normal().x, c.get_normal().y, c.get_normal().z, c.get_position().x, c.get_position().y, c.get_position().z])

func _initialize() -> void:
	var e := OS.get_environment("LOT")
	if e != "": LOT = e
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	p = m.player
	m.set_physics_process(false)
	for round_i in 2:
		m.district.leaf_slide(LOT, true)
		for i: int in 40: await process_frame
		await _push("round %d OPEN" % round_i)
		m.district.leaf_slide(LOT, false)
		for i: int in 40: await process_frame
		await _push("round %d SHUT" % round_i)
	quit(0)
