extends SceneTree
# WIRING CHECK. #450 merged a module that nothing called: every test passed, every render looked right, and the game was
# unchanged. This test is the cheap answer to that, and it fails loudly in two ways.
#
#   1. STATIC: every script in the game's own tree (world, actors, player, ui, not tests) must be referenced by something
#      outside tests/. A module only a test knows about is a module the game does not run.
#   2. RUNTIME: the real scene is booted, the cafe is entered through the game's own door path, and the passes that are
#      supposed to change what the player sees are asserted to exist as nodes. A pass that is called but does nothing fails
#      here too, because the node would be missing.
#
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/wiring.gd
# Exit code 0 when everything is wired, 1 when something is not, so CI or a shell loop can gate on it.
var failures: Array = []

func _initialize():
	_static()
	await _runtime()
	print("----")
	if failures.size() == 0:
		print("WIRING OK")
		quit(0)
	else:
		for f in failures: print("WIRING FAIL: ", f)
		quit(1)

func _static() -> void:
	var dirs := ["res://world", "res://actors", "res://player", "res://ui"]
	var scripts: Array = []
	for d in dirs: _walk(d, scripts)
	# every other script in the project, tests included, as the pool of possible referrers
	var all: Array = []
	_walk("res://", all)
	var others := {}
	for p in all:
		if String(p).begins_with("res://tests/"): continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null: continue
		others[p] = f.get_as_text()
		f.close()
	var orphans: Array = []
	for p in scripts:
		var base := String(p).get_file()
		var found := false
		for q in others:
			if q == p: continue
			if String(others[q]).contains(base):
				found = true
				break
		if not found: orphans.append(p)
	orphans.sort()
	print("static: scripts in the game tree=", scripts.size(), " unreferenced=", orphans.size())
	for o in orphans:
		failures.append("no call site outside tests/: " + String(o))
		print("  UNREFERENCED ", o)

func _walk(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n.begins_with("."):
			n = d.get_next()
			continue
		var p := dir.path_join(n)
		if d.current_is_dir():
			if n != "tests" or dir != "res://": _walk(p, out)
		elif n.ends_with(".gd"):
			out.append(p)
		n = d.get_next()
	d.list_dir_end()

func _runtime() -> void:
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 6: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room = m.interior
	if room == null:
		failures.append("runtime: the cafe never built")
		return
	# the passes that are supposed to change what the player sees, as nodes the room must own.
	# ADDING A PASS? ADD IT TO THIS LIST IN THE SAME PR. A pass that runs and does nothing passes the static half and only
	# this list catches it; the reason this test exists is that a module shipped once with no caller at all and every test
	# passed, so the list is the part that has to grow with the room.
	for want in ["InteriorTex", "PoolDecals", "CounterLight", "BoardFace"]:
		var n = room.get_node_or_null(want)
		print("runtime: ", want, " present=", n != null)
		if n == null: failures.append("runtime: the cafe has no " + String(want) + " node")
	# and the texture pass must actually have replaced the shell, not merely run
	var tex := room.get_node_or_null("TexWall") as MeshInstance3D
	if tex == null:
		failures.append("runtime: the texture pass ran but produced no wall mesh")
	else:
		print("runtime: wall mesh tris=", tex.mesh.surface_get_array_len(0) / 3)
	var shell_visible := false
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name).contains("interior_") and (n as MeshInstance3D).is_visible_in_tree():
			shell_visible = true
	if shell_visible: failures.append("runtime: the old shell is still drawn on top of the textured one")
	# THE WALK-IN PASS. Everything above entered the cafe by calling _enter_fade, which is the TAP path: it would pass
	# with walking broken, which is the same shape of failure as a test that integrates the thing it claims to test.
	# So leave, then reach a different interior the way a player does - walk at its door with touch input only.
	m._leave_fade()
	for i in 90:
		await process_frame
		if not m._fading and String(m.inside_kind) == "": break
	if String(m.inside_kind) != "":
		failures.append("walk-in: could not leave the cafe, so the walk test cannot start")
	else:
		var dr = null
		for d in m.doors:
			if String(d.kind) == "konbini": dr = d
		if dr == null:
			failures.append("walk-in: no konbini door in the map")
		else:
			var p := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
			var outward := Vector3(float(dr.get("side", 1)), 0.0, 0.0)
			if dr.has("ret"):
				var r := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
				if r.distance_to(p) > 0.01: outward = (r - p).normalized()
			m.player.teleport(p + outward * 2.2)
			m.player.yaw = 0.0
			for i in 4: await process_frame
			m.player.touch.move = Vector2(-outward.x, -outward.z)
			var frames := 0
			for i in 240:
				await physics_frame
				frames += 1
				if String(m.inside_kind) != "": break
			m.player.touch.move = Vector2.ZERO
			print("runtime: walk-in reached '", String(m.inside_kind), "' after ", frames, " physics frames")
			if String(m.inside_kind) != "konbini":
				failures.append("walk-in: walking at the konbini door did not enter it (inside='" + String(m.inside_kind) + "')")
