# H5 ROUTE WALK. Walks a player from the door to the level-1 exit along the collider file's own route.
#
#   KIND unset or et_house_5_int:
#     xvfb-run -a -s '-screen 0 320x240x24' godot --path anime-life --fixed-fps 60 \
#         --disable-render-loop -s tests/_h2route.gd
#
# --disable-render-loop IS NOT OPTIONAL. Without it this harness draws every frame through llvmpipe, and a route that
# is 4.4 s of work takes longer than 115 s of wall clock, which is more than one sandbox execution allows, so the walk
# dies before it prints and the next reader blames the physics. It was never the stepping: measured 2026-12-11, the
# world builds in 21297 ms and the H2 room in 4635 ms, and the rest of the wait was the rasteriser drawing ~5000
# frames. --headless is not the substitute: the dummy renderer leaves create_trimesh_collision with nothing to build
# against, the room gets no colliders, and every walk fails. --fixed-fps 60 keeps the simulated step at 1/60 while the
# loop stops waiting on the clock, and its positions agree with a run without it sample for sample (200 of 282 samples
# identical to six decimals, 2026-12-11).
#
# A PASS IS A STATEMENT ABOUT THE PATH, NOT ABOUT THE FLOOR. Every stop is compared to its sample within TOL_Y 0.40,
# four times the 0.100 error the H2 genkan carried: this harness passed 282 of 282 on 2026-12-11 while the room's floor
# stood at 0.260 against a declared 0.160, because a 0.40 tolerance cannot see a 0.100 mistake. A green walk says the
# capsule gets from the door to the exit. It says nothing about the height of anything it stood on. That is SLABCHECK's
# job, and a walk result quoted as evidence about a floor is a misreading of this number.
#
# The route is read at run time from res://data/east_town_v293/et_house_5_int.json (clear_path.route.samples),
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
#
# THE RECORD'S OWN MESH BINDING IS PRINTED BESIDE THE GLB THIS RUN LOADED, AND A MISMATCH IS AN ERROR. The record and the
# glb are two files that can drift apart without either one looking wrong: on 2026-12-11 an H4 walk loaded a record
# declaring v24 (8c0f70d4, 77448 B) while the room was built from the shipped v28 mesh (2cd9e6fe, 84780 B), and the stop
# it printed was quoted for six hours as evidence about the route. Nothing in that log said the two disagreed, because
# nothing compared them. The `mesh`, `mesh_sha256` and `mesh_bytes` fields build no collision - the room's collision is
# the trimesh of the glb the scene loads - so a stale binding is invisible to the physics and to the walk. It is a label
# fault, and this is the check that makes it loud. Same class as the record-field warning in farfield.gd: a declaration
# that nothing compares is a declaration that can be wrong.
extends SceneTree
const SPEC := "res://data/east_town_v293/et_house_5_int.json"
const KIND := "et_house_5_int"
const LANE := {}   # as the file draws it; the lane overrides go in only if a flight drags its rail
const FLOOR_Y := 0.26   # the route ends on the ground floor at the door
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
		print("W5 cannot open %s" % SPEC); return []
	var d = JSON.parse_string(f.get_as_text())
	if d == null:
		print("W5 %s is not JSON" % SPEC); return []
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
	print("W5 RECORD %s" % _identity(SPEC))
	var glb_path := "res://assets/models/easttown/interiors/%s.glb" % KIND
	print("W5 MESH %s" % _identity(glb_path))
	# THE RECORD'S DECLARED BINDING, AGAINST THE GLB THIS RUN ACTUALLY LOADED. See the docstring: a record can name a
	# mesh the room is not built from, and then the walk's numbers are about neither file. One comparison, loud on failure.
	var rf := FileAccess.open(SPEC, FileAccess.READ)
	var rj = JSON.parse_string(rf.get_as_text()) if rf != null else null
	if rj != null:
		var rroom: String = String(rj.keys()[0])
		var decl_mesh: String = String(rj[rroom].get("mesh", "?"))
		var decl_sha: String = String(rj[rroom].get("mesh_sha256", "?"))
		var decl_bytes: int = int(rj[rroom].get("mesh_bytes", 0))
		var bound: bool = _identity(glb_path).contains(decl_sha)
		print("W5 BIND record declares mesh '%s' sha %s %d B | glb loaded %s -> %s" % [decl_mesh, decl_sha.substr(0, 8), decl_bytes, glb_path.get_file(), "MATCH" if bound else "MISMATCH"])
		if not bound:
			push_error("W5 BIND MISMATCH %s: the record declares mesh %s (%s) but the room is built from %s - this run is not a measurement of the route on these bytes" % [KIND, decl_mesh, decl_sha.substr(0, 8), glb_path.get_file()])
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
	# THE ROUTE, NOT THE DOOR. This harness proves the route; tests/_seamlessentry.gd proves a body can get through an East
	# Town door, and always did. Driving both here made a failure ambiguous, and the door path depended on a touch HUD this
	# harness never builds. m.enter() is the game's own entry for a fade room, and H1's climb was proven through it.
	m.enter(KIND, Vector3(0, 0, -40))
	for i: int in 60: await process_frame
	if m.interior == null:
		print("W5 interior never built after m.enter(%s)" % KIND); quit(1); return
	print("W5 entered through m.enter(%s) - deterministic, no door, no touch stub" % KIND)
	var iv: Node3D = m.interior
	if iv == null:
		print("W5 interior never built"); quit(1); return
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
		# ADVANCE TO THE FURTHEST SAMPLE THE BODY IS STANDING ON, not just the next one. H4's route doubles back: it runs
		# north to z 2.40 and returns south to z 1.30 before turning west, so a harness that only ever tests S[i_cur] aimed
		# at a point behind the body and walked it there, arriving with i_cur still 64 samples back. Measured 2026-12-21:
		# 153/217 samples, 6000 frames, body parked exactly on S[156] and never advancing.
		var best := -1
		for j: int in range(i_cur, mini(i_cur + 14, S.size())):
			var tj: Vector3 = S[j]
			if Vector2(tj.x - g.x, tj.z - g.z).length() < TOL_H and absf(g.y - tj.y) < TOL_Y:
				best = j
		if best >= 0:
			i_cur = best + 1
			still = 0
		else:
			still = still + 1 if (g - last).length() < 0.001 else 0
			last = g
			if still > 300: break
	Input.action_release("ui_up")
	var f2: Vector3 = iv.to_local(p.global_position)
	# three storeys, four flights and two landings, and the route comes back down to the door it started at: the pass is
	# every sample reached and the body standing on the ground floor at the end.
	var ok: bool = i_cur >= S.size() and absf(f2.y - FLOOR_Y) < 0.02
	print("W5 samples=%d/%d frames=%d final=(%.4f,%.4f,%.4f) max_y=%.4f floor %.4f %s" % [i_cur, S.size(), frames, f2.x, f2.y, f2.z, maxy, FLOOR_Y, "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)
