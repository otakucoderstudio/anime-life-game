extends Node
# The entry gate, measured both ways in one run.
#   A. after the gate: how many shell doors the world offers, and how many of the 40 the game lets you enter.
#   B. the control: put one lot's trigger back by hand at runtime and prove the entry path still works, so a zero in
#      (A) is the gate and not a broken instrument.
func _ready():
	var m: Node3D = load("res://world/main.tscn").instantiate()
	add_child(m)
	for i in 10: await get_tree().physics_frame
	var shell_kinds := ["small_shop", "office", "shop_floor"]
	var n := 0
	for dr in m.doors:
		if shell_kinds.has(String(dr.get("kind", "?"))): n += 1
	print("SHELLGATE offered in m.doors=%d (the gate is on)" % n)
	var offered := 0; var entered := 0
	for dr in m.doors:
		if not shell_kinds.has(String(dr.get("kind", "?"))): continue
		var r := await _try(m, dr)
		offered += r[0]; entered += r[1]
	print("SHELLGATE walked up to %d shell doors: offered %d, entered %d" % [n, offered, entered])
	# B. control
	var d = m.get("district")
	var inst = d.get_node_or_null("ShellInstaller")
	var e = inst.plan[0]
	var dr2: Dictionary = inst.door_for(e)
	m.doors.append(dr2)
	var r2 := await _try(m, dr2)
	print("SHELLGATE control: lot %s trigger put back by hand -> offered %s, entered %s, inside=%s" % [String(e.l.get("id","?")), str(r2[0]), str(r2[1]), String(m.inside_kind)])
	get_tree().quit(0)

func _try(m, dr) -> Array:
	var p := Vector3(dr.p[0], 0.0, dr.p[2])
	var ret := Vector3(dr.ret[0], 0.0, dr.ret[2]) if dr.has("ret") else p + Vector3(0, 0, 3)
	var out := (ret - p); out.y = 0
	if out.length() < 0.1: out = Vector3(0, 0, 1)
	out = out.normalized()
	m.player.teleport(p + out * 0.9 + Vector3(0, 0.1, 0))
	for i in 40: await get_tree().physics_frame
	var shown: bool = m.player.touch.obtn.visible
	m.player.touch._open = true
	for i in 40: await get_tree().physics_frame
	var inside := String(m.inside_kind) != ""
	if inside: m.exit_interior(); for i in 10: await get_tree().physics_frame
	m.player.touch._open = false
	return [1 if shown else 0, 1 if inside else 0]
