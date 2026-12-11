extends Node
# THE H1 WELL'S RAILS, measured on the mesh rather than read off a picture. Run it as a scene:
#
#   cd anime-life
#   godot --headless --path . res://tests/_h1rail.tscn
#
# Exit code 0 when every check passes, 1 otherwise. H1_RAIL_TRACE=1 prints every sampled x.
#
# For each rail band it finds the z range where the top surface stands 1.0 m above the level-1 floor,
# scans the full width of the opening at the band's centre line to get the band's actual run along x,
# and prints the top height at two probe points with the floor it was measured against.
#
# Why it exists: the record used to declare only a thickness and a z band, so nothing said how tall the
# rail is or where along x it stops. A walk that stopped at the north edge read as a controller fault
# for half a day; it was a 1.0 m rail doing its job, and a corner with no rail doing its job too.
# What it checks, and what the record at docs/notes/h1-interior-cut-2026-12-11/ says:
#   - both bands stand 1.000 m above the level-1 floor (3.380), so top 4.380;
#   - the north band runs the whole opening along x, -2.8444..0.9606;
#   - the south band runs x -2.0944..0.9606 and the south-west corner, x -2.8444..-2.0944, is
#     deliberately open: that corner is the way off the flight, the top tread sits at x -2.4700 inside
#     it, and closing it would trap a player on the top tread.

const INT := "res://assets/models/easttown/interiors/et_house_1_int.glb"
const FLOOR := 3.38
const RAIL_H := 1.0
const OPEN_X0 := -2.8444      # the opening's own edges, from the record's level_openings
const OPEN_X1 := 0.9606

var w: Node3D
var passed := 0
var failed := 0
var trace_on := false

func _check(nm: String, ok: bool, detail: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("H1RAIL %s  %s  %s" % ["PASS" if ok else "FAIL", nm, detail])

func _ready():
	trace_on = OS.get_environment("H1_RAIL_TRACE") != ""
	w = Node3D.new(); add_child(w)
	var inst: Node3D = (load(INT) as PackedScene).instantiate(); w.add_child(inst)
	await get_tree().process_frame
	var mb := StaticBody3D.new(); mb.collision_layer = 1; mb.collision_mask = 0; w.add_child(mb)
	for g in inst.find_children("*", "MeshInstance3D", true, false):
		var m := g as MeshInstance3D
		if m.mesh == null: continue
		var cs := CollisionShape3D.new(); cs.shape = m.mesh.create_trimesh_shape(); cs.transform = m.global_transform
		mb.add_child(cs)
	await get_tree().physics_frame
	var space := get_tree().root.get_world_3d().direct_space_state
	print("H1RAIL measured against floor %.3f, rail top expected %.3f, opening x %.4f..%.4f" % [FLOOR, FLOOR + RAIL_H, OPEN_X0, OPEN_X1])

	# ---- the z band of each rail, found where the top stands at rail height
	for nm in ["north", "south"]:
		var xprobe := -1.0 if nm == "north" else 0.0
		var z0 := 2.30 if nm == "north" else 1.35
		var z1 := 2.60 if nm == "north" else 1.60
		var first := -999.0; var last := -999.0
		var z := z0
		while z <= z1:
			var q := PhysicsRayQueryParameters3D.create(Vector3(xprobe, 6.0, z), Vector3(xprobe, -2.0, z))
			q.collision_mask = 1
			var h := space.intersect_ray(q)
			if not h.is_empty() and absf(h["position"].y - (FLOOR + RAIL_H)) < 0.002:
				if first == -999.0: first = z
				last = z
			z += 0.001
		print("H1RAIL %s band z %.4f..%.4f at x %.2f (width %.4f)" % [nm, first, last, xprobe, last - first])
		_check("%s band stands at rail height" % nm, first > -900.0, "band z %.4f..%.4f" % [first, last])

	# ---- the run along x, at each band's centre line, sampled across the whole opening
	var runs_by := {}
	for nm in ["north", "south"]:
		var zc := 2.434 if nm == "north" else 1.466
		var inside := []
		var x := OPEN_X0 - 0.10
		while x <= OPEN_X1 + 0.10:
			var q2 := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, zc), Vector3(x, -2.0, zc))
			q2.collision_mask = 1
			var h2 := space.intersect_ray(q2)
			var is_rail: bool = (not h2.is_empty()) and absf(h2["position"].y - (FLOOR + RAIL_H)) < 0.002
			inside.append([x, is_rail])
			x += 0.005
		var runs := []
		var cur := -999.0
		for p in inside:
			if p[1] and cur == -999.0: cur = p[0]
			elif not p[1] and cur != -999.0:
				runs.append([cur, p[0] - 0.005]); cur = -999.0
		if cur != -999.0: runs.append([cur, OPEN_X1 + 0.10])
		runs_by[nm] = runs
		var txt := ""
		for r in runs: txt += " x %.4f..%.4f" % [r[0], r[1]]
		print("H1RAIL %s runs at z %.3f:%s" % [nm, zc, (" none" if runs.is_empty() else txt)])

	# ---- the top height at two points, each with the floor it was measured against
	for p in [[-1.0, 2.434], [0.0, 1.466]]:
		var q3 := PhysicsRayQueryParameters3D.create(Vector3(p[0], 6.0, p[1]), Vector3(p[0], -2.0, p[1]))
		q3.collision_mask = 1
		var h3 := space.intersect_ray(q3)
		var top: float = h3["position"].y if not h3.is_empty() else -999.0
		print("H1RAIL top at x %.2f z %.3f: %.4f against floor %.3f, height above floor %.4f" % [p[0], p[1], top, FLOOR, top - FLOOR])
		_check("rail top at x %.2f is 1.000 m above the floor" % p[0], absf((top - FLOOR) - RAIL_H) < 0.002, "top %.4f, floor %.3f, height %.4f" % [top, FLOOR, top - FLOOR])

	# ---- the shape the record declares: north the whole opening, south from -2.0944, corner open
	var north_runs: Array = runs_by["north"]
	var south_runs: Array = runs_by["south"]
	var n_cover := 0.0
	for r in north_runs: n_cover += r[1] - r[0]
	_check("north rail runs the whole opening", n_cover > (OPEN_X1 - OPEN_X0) - 0.05, "covered %.4f of %.4f" % [n_cover, OPEN_X1 - OPEN_X0])
	var corner_closed := false
	for r in south_runs:
		if r[0] < -2.0944 - 0.01 and r[1] > OPEN_X0 - 0.01: corner_closed = true
	_check("south-west corner is open, as the record says it is", not corner_closed,
		"south band %s; the corner x %.4f..-2.0944 is the way off the flight and the top tread sits at x -2.4700 inside it, so this is intentional, not missing geometry" % [str(south_runs), OPEN_X0])
	var south_start := 999.0
	for r in south_runs: south_start = minf(south_start, r[0])
	_check("south rail starts at x -2.0944", absf(south_start - (-2.0944)) < 0.01, "first south run starts at x %.4f" % south_start)

	print("H1RAIL RESULT: %d passed, %d failed" % [passed, failed])
	w.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failed == 0 else 1)
