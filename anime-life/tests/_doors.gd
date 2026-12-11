extends Node
# EVERY ENTERABLE DOOR IN THE WORLD: does it have a leaf, does the leaf open when the player stands at
# the door, and does it close again when he walks away. Run as a scene:
#
#   cd anime-life
#   godot --headless --path . res://tests/_doors.tscn
#
# Exit code 0 when every door behaves as the record says it does, 1 otherwise. DOORS_REPORT=1 prints
# every door and never fails, which is how the expected table below was measured in the first place.
#
# How it measures: a door's leaf is the nearest leaf record of any mechanism (district animated fronts,
# district hinged and sliding leaves, far-shop leaves, and the east town and informal kit multimesh
# leaves). Standing at the door means standing on the door's own enter point, which is where the player
# taps Open. A leaf "opens" when its own open fraction reaches 1 (or its animation position advances),
# and "closes" when it returns to 0 after the player has walked 12 m off. Nothing is inferred from code.
#
# The world is stepped at a raised tick rate and time scale so 693 doors fit in one run; every mechanism
# here is time based, so it reaches the same fractions, just sooner.

const KINDS_NOTE := "measured 2026-12-11"
# HOW WIDE A LEAF COUNTS AS "AT THE DOOR". Calibrated from this world, not chosen: every door that opens has its leaf
# within 0.45 m, and every door that does not has its nearest leaf at 1.65 m or more. Nothing sits in the gap, so 1.50 m
# separates the two populations cleanly.
const LEAF_WINDOW := 1.50
# DOORS THAT DO NOT OPEN TODAY, by position, with what is actually at them. The harness fails if one of these starts
# working (good: delete the row) or if a door outside this list stops working (bad: find it). Measured, not asserted.
#   leaf none  - no leaf of any mechanism within 1.50 m: the doorway is a painted front
#   leaf far   - a leaf of a NEIGHBOURING front sits 1.65 to 2.21 m away and does not move for this door
#   leaf far   - the nearest leaf is 1.65 to 2.21 m away, which is a neighbouring front's leaf, not this door's
const PENDING := [
	[-9.72, -130.70, "supermarket", "leaf far 2.04 m"],
	[-9.72, -86.10, "library", "leaf none, nearest 3.05 m"],
	[-9.72, -68.45, "boutique", "leaf far 1.88 m"],
	[10.15, -80.00, "metro", "leaf far 2.21 m"],
	[9.72, -65.25, "home", "leaf none, nearest 3.74 m"],
	[-30.71, -56.00, "apartment_b", "leaf far 1.80 m"],
	[-29.31, -68.00, "house_a", "leaf far 1.67 m"],
	[-30.11, -80.00, "house_b", "leaf far 1.96 m"],
	[-9.72, -58.00, "apartment_a", "leaf far 1.86 m"],
	[36.20, -110.40, "school", "leaf far 1.65 m"],
	[12.80, 184.50, "barber", "leaf none, nearest 9.32 m"],
	[-82.80, 190.10, "electronics", "leaf none, nearest 9.92 m"],
	[82.80, 185.20, "clothing", "leaf none, nearest 10.36 m"],
	[57.20, 190.10, "bookstore", "leaf none, nearest 9.92 m"],
]

var report_only := false
var recs := []        # [origin, mechanism, payload]
var fails := 0
var passes := 0

func _state(pl: Dictionary) -> float:
	match String(pl["mech"]):
		"anim_door":
			return (pl["ap"] as AnimationPlayer).current_animation_position / maxf(0.001, pl["len"])
		"door_leaf", "far_leaf":
			# READ THE RECORD, NOT A COPY. Both mechanisms keep their open fraction in the record dictionary the driver
			# updates every frame; capturing the number once at build time freezes it at 0 and every one of these doors
			# reads as stuck. This was the harness's own defect: it reported 9 doors stuck that were only being watched
			# through a stale copy of the value.
			return float((pl["ref"] as Dictionary)["t"])
		"et_leaf", "inf_leaf":
			return float(pl["ops"][pl["i"]])
	return -1.0

func _ready():
	report_only = OS.get_environment("DOORS_REPORT") != ""
	Engine.physics_ticks_per_second = 300
	Engine.time_scale = 30.0
	var m: Node3D = load("res://world/main.tscn").instantiate()
	add_child(m)
	for i in 10: await get_tree().physics_frame
	m.player.set_physics_process(false)
	var d = m.get("district"); var ff = m.get("far_field")
	for ad in d.anim_doors:
		var ap: AnimationPlayer = ad["ap"]
		var ln := 0.0
		if ap.has_animation("doors_open"): ln = ap.get_animation("doors_open").length
		recs.append([ad["center"], "anim_door", {"mech": "anim_door", "ap": ap, "len": ln, "ref": ad}])
	for dl in d.door_leaves:
		recs.append([(dl["node"] as Node3D).global_position, "door_leaf", {"mech": "door_leaf", "t": dl["t"], "ref": dl}])
	for fl in ff.far_leaves:
		recs.append([(fl["node"] as Node3D).global_position, "far_leaf", {"mech": "far_leaf", "t": fl["t"], "ref": fl}])
	for rec in ff.et_leaf:
		var bases: Array = rec[1]; var ops: Array = rec[2]
		for i in bases.size():
			recs.append([(bases[i] as Transform3D).origin, "et_leaf", {"mech": "et_leaf", "ops": ops, "i": i, "ref": rec}])
	for rec2 in ff.inf_leaf:
		var bases2: Array = rec2[1]; var ops2: Array = rec2[2]
		for i in bases2.size():
			recs.append([(bases2[i] as Transform3D).origin, "inf_leaf", {"mech": "inf_leaf", "ops": ops2, "i": i, "ref": rec2}])
	print("DOORS world: %d enterable doors, %d leaf records" % [m.doors.size(), recs.size()])

	var by_kind := {}
	var pending_left := {}
	for dr in m.doors:
		var k := String(dr.get("kind", "?"))
		var p := Vector3(dr.p[0], 0.0, dr.p[2])
		var ret := Vector3(dr.ret[0], 0.0, dr.ret[2]) if dr.has("ret") else p + Vector3(0, 0, 3)
		var out := ret - p; out.y = 0.0
		if out.length() < 0.1: out = Vector3(0, 0, 1)
		out = out.normalized()
		var best := 1e9; var bestp: Dictionary = {}
		for r in recs:
			var dd: float = (r[0] as Vector3).distance_to(p)
			if dd < best: best = dd; bestp = r[2]
		var has_leaf: bool = best <= LEAF_WINDOW
		var opened := false; var closed := false
		var s0 := -1.0; var s1 := -1.0; var s2 := -1.0
		if has_leaf:
			m.player.teleport(p + out * 12.0 + Vector3(0, 0.1, 0))
			for i in 14: await get_tree().physics_frame
			s0 = _state(bestp)
			m.player.teleport(p + out * 0.9 + Vector3(0, 0.1, 0))
			for i in 40:
				await get_tree().physics_frame
				s1 = _state(bestp)
				if s1 >= 0.99: break
			opened = s1 >= 0.99
			m.player.teleport(p + out * 12.0 + Vector3(0, 0.1, 0))
			for i in 40:
				await get_tree().physics_frame
				s2 = _state(bestp)
				if s2 <= 0.01: break
			closed = s2 <= 0.01
		var ok: bool = has_leaf and opened and closed
		var idx := _pending_index(p)
		if idx >= 0:
			if ok:
				print("DOORS FIXED %-22s p (%.2f, %.2f) now opens and closes: delete its PENDING row" % [k, p.x, p.z])
			else:
				pending_left[idx] = true
		elif not ok:
			fails += 1
			print("DOORS FAIL %-22s p (%.2f, %.2f)  leaf %s at %.2f m  rest %.2f open %.2f back %.2f" % [k, p.x, p.z, str(has_leaf), best, s0, s1, s2])
		else:
			passes += 1
		var r: Dictionary = by_kind.get(k, {"n": 0, "ok": 0})
		r["n"] = int(r["n"]) + 1
		if ok: r["ok"] = int(r["ok"]) + 1
		by_kind[k] = r
	var ks := by_kind.keys(); ks.sort()
	for k in ks:
		var r: Dictionary = by_kind[k]
		print("DOORS kind %-24s doors %3d  open and close %3d" % [k, r["n"], r["ok"]])
	var missing := 0
	for i in PENDING.size():
		if not pending_left.has(i):
			missing += 1
			print("DOORS FAIL pending row gone: %s at (%.2f, %.2f) - %s" % [String(PENDING[i][2]), float(PENDING[i][0]), float(PENDING[i][1]), String(PENDING[i][3])])
	var total: int = m.doors.size()
	print("DOORS RESULT: %d doors, %d open and close, %d pending (listed above), %d unexpected failures, %d pending rows no longer failing" % [total, passes, pending_left.size(), fails, missing])
	get_tree().quit(0 if (report_only or (fails == 0 and missing == 0)) else 1)

func _pending_index(p: Vector3) -> int:
	for i in PENDING.size():
		if absf(float(PENDING[i][0]) - p.x) < 0.05 and absf(float(PENDING[i][1]) - p.z) < 0.05: return i
	return -1
