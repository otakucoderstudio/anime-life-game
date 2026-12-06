extends SceneTree
# WALK-IN CHECK: boot the real scene and reach each player-facing interior the way a player does - by walking at the
# door with touch input, no tap and no _enter_fade call. Then leave by the game's own exit path before the next one, so
# one result cannot be another's leftover.
var m
const KINDS := ["cafe", "konbini", "ramen", "bakery", "supermarket", "library", "pharmacy", "boutique"]
var fails: Array = []

func _initialize():
	m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 8: await process_frame
	for kind in KINDS:
		var dr = _door_of(kind)
		if dr == null:
			fails.append(kind + ": no door in the map")
			print(kind, ": NO DOOR IN THE MAP")
			continue
		await _walk_in(kind, dr)
		if String(m.inside_kind) != "":
			await _leave()
			if String(m.inside_kind) != "":
				fails.append(kind + ": could not leave again")
	print("----")
	if fails.size() == 0: print("WALK-IN OK: ", KINDS.size(), " interiors")
	else: for f in fails: print("WALK-IN FAIL: ", f)
	quit(0 if fails.size() == 0 else 1)

func _door_of(kind: String):
	for dr in m.doors:
		if String(dr.kind) == kind: return dr
	return null

func _walk_in(kind: String, dr) -> void:
	var p := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var outward := Vector3(float(dr.get("side", 1)), 0.0, 0.0)
	if dr.has("ret"):
		var r := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
		if r.distance_to(p) > 0.01: outward = (r - p).normalized()
	var inward := -outward
	var pl = m.player
	pl.teleport(p + outward * 2.2)
	pl.yaw = 0.0
	for i in 4: await process_frame
	pl.touch.move = Vector2(inward.x, inward.z)
	var frames := 0
	for i in 240:
		await physics_frame
		frames += 1
		if String(m.inside_kind) != "": break
	pl.touch.move = Vector2.ZERO
	var got := String(m.inside_kind)
	var ok: bool = got == kind
	if not ok: fails.append(kind + ": walked at the door and ended inside '" + got + "'")
	print(kind, ": walked in after ", frames, " physics frames -> '", got, "'", "" if ok else "   <-- WRONG")

func _leave() -> void:
	for i in 120:                      # the enter fade is still running when inside_kind flips; _leave_fade ignores a call made mid-fade
		await process_frame
		if not m._fading: break
	m._leave_fade()
	for i in 120:
		await process_frame
		if String(m.inside_kind) == "": return
