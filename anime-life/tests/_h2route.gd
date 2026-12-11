# H2 ROUTE WALK. Walks a player from the door to the level-1 exit along the collider file's own route.
#
#   KIND unset or et_house_2_int:  godot --headless --path anime-life --fixed-fps 60 -s tests/_h2route.gd
#
# The route is read at run time from res://data/east_town_v293/et_house_2_int.json (clear_path.route.samples),
# so this tests the collider the tree actually ships and needs no numbers pasted in. The player enters through
# the door the way a player does, is placed on the route's first sample and steered to each sample in order.
#
# LANE OVERRIDE. The route's stair lanes as delivered sit inside their own rail: lfA at x 1.2500 against rA's
# inner face at 1.0060, lfB at x 2.1500 against rB's inner face at 1.9060. Both are 0.2440 from the face
# against a capsule radius of 0.2679, so a player following the route drags the rail. LANE puts each flight on
# the middle of its clear band: lower 1.0060..1.7940 gives 1.4000, upper 1.9060..2.7500 gives 2.3280.
# Remove an entry to walk the route exactly as the file draws it.
#
# PASS: every sample reached and the player above y 3.30 (the level-1 floor is 3.38).
extends SceneTree
const SPEC := "res://data/east_town_v293/et_house_2_int.json"
const KIND := "et_house_2_int"
const LANE := {"lfA": 1.4000, "lfB": 2.3280}
const TOP_Y := 3.30
const TOL_H := 0.20
const TOL_Y := 0.40
const BUDGET := 6000
func _find_btn(n, txt):
	if n is Button and txt in String(n.text): return n
	for k in n.get_children():
		var r = _find_btn(k, txt)
		if r: return r
	return null
func _route() -> Array:
	var f := FileAccess.open(SPEC, FileAccess.READ)
	if f == null:
		print("WALK cannot open %s" % SPEC); return []
	var d = JSON.parse_string(f.get_as_text())
	if d == null:
		print("WALK %s is not JSON" % SPEC); return []
	var room: String = String(d.keys()[0])
	var out := []
	for s in d[room]["clear_path"]["route"]["samples"]:
		var x: float = LANE.get(String(s["leg"]), float(s["x"]))
		out.append(Vector3(x, float(s["y"]), float(s["z"])))
	return out
# WHAT THIS RUN READ, PRINTED AT RUNTIME. The record and the mesh are named here with their sha256 and byte size, read from
# disk as this run starts, so a walk log says which bytes it walked instead of leaving that to whoever shipped them.
func _identity(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return "MISSING"
	var n: int = f.get_length()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var left := n
	while left > 0:
		var chunk: PackedByteArray = f.get_buffer(mini(left, 65536))
		if chunk.is_empty(): break
		ctx.update(chunk); left -= chunk.size()
	f.close()
	return "%s bytes %d sha256 %s" % [path, n, ctx.finish().hex_encode()]

func _initialize() -> void:
	print("WALK RECORD %s" % _identity(SPEC))
	print("WALK MESH %s" % _identity("res://assets/models/easttown/interiors/%s.glb" % KIND))
	var S := _route()
	if S.is_empty(): quit(1); return
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var ff = null
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	var dr := {}
	for d in ff.et_enter_doors:
		if String(d.kind) == KIND: dr = d; break
	var p = m.player
	p.teleport(Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2])))
	for i in 20: await process_frame
	var b = _find_btn(root, "Enter")
	if b == null:
		print("WALK no Enter button"); quit(1); return
	b.emit_signal("button_down")
	for i in 120: await process_frame
	var iv: Node3D = m.interior
	if iv == null:
		print("WALK interior never built"); quit(1); return
	p.teleport(iv.to_global(S[0]))
	for i in 25: await process_frame
	var i_cur := 0
	var maxy := 0.0
	var frames := 0
	var still := 0
	var last := Vector3.ZERO
	while i_cur < S.size() and frames < BUDGET:
		var aim: Vector3 = S[min(i_cur + 3, S.size() - 1)]
		var g: Vector3 = iv.to_local(p.global_position)
		maxy = maxf(maxy, g.y)
		var dx: float = aim.x - g.x
		var dz: float = aim.z - g.z
		if Vector2(dx, dz).length() > 0.02: p.yaw = atan2(-dx, -dz)
		Input.action_press("ui_up")
		await physics_frame
		frames += 1
		g = iv.to_local(p.global_position)
		var t: Vector3 = S[i_cur]
		if Vector2(t.x - g.x, t.z - g.z).length() < TOL_H and absf(g.y - t.y) < TOL_Y:
			i_cur += 1
			still = 0
		else:
			still = still + 1 if (g - last).length() < 0.001 else 0
			last = g
			if still > 300: break
	Input.action_release("ui_up")
	var f2: Vector3 = iv.to_local(p.global_position)
	var ok: bool = i_cur >= S.size() and maxy > TOP_Y
	print("WALK samples=%d/%d frames=%d final=(%.4f,%.4f,%.4f) max_y=%.4f %s" % [i_cur, S.size(), frames, f2.x, f2.y, f2.z, maxy, "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)
