extends SceneTree
# What is actually cut into house 4's shell wall, measured from the built room.
#
# The question is whether the door slot in our wall is 1.0200 wide with a head at 2.2000, or a full-height slot
# from 0.2000 to 3.2000. A document cannot answer it and neither can a collision box list: the wall is a mesh, so
# this walks a grid across each wall plane and asks the physics what is there.
#
#   timeout 110 xvfb-run -a -s "-screen 0 1280x720x24" Godot_v4.3-stable_linux.x86_64 --path anime-life \
#     --rendering-driver opengl3 --resolution 1280x720 -s tests/h4door.gd
#
# The room is entered the way the game enters it, so the shell carries the trimesh collision the game gives it.
var m: Node
var shell: Node3D

func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_4_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	shell = m.interior.outer_shell
	if shell == null:
		print("H4 no shell in this room"); quit(1); return
	print("H4 shell %s at %s" % [shell.name, str(shell.global_transform.origin)])
	var org: Vector3 = m.interior.global_position
	var bb := _bounds(shell)
	print("H4 shell bounds x %.4f..%.4f y %.4f..%.4f z %.4f..%.4f (room frame)" % [
		bb.position.x - org.x, bb.end.x - org.x, bb.position.y - org.y, bb.end.y - org.y,
		bb.position.z - org.z, bb.end.z - org.z])
	_scan_door(org)
	_scan_wall("front", org, Vector3(0, 0, -1), Vector3(0, 0, -2.2668), -2.4137, -2.2668)
	_scan_wall("east", org, Vector3(-1, 0, 0), Vector3(2.9167, 0, 0), 2.9167, 3.0613)
	_scan_wall("west", org, Vector3(1, 0, 0), Vector3(-2.9167, 0, 0), -3.0613, -2.9167)
	quit()

# A grid across the front wall, from inside the room. "open" means the ray crossed the wall's own thickness band
# without hitting anything in it.
func _scan_door(org: Vector3) -> void:
	var space := shell.get_world_3d().direct_space_state
	var open_x: Array = []
	var open_y: Array = []
	var rows := {}
	var x0 := -1.40
	var x1 := 1.40
	var y0 := 0.10
	var y1 := 3.30
	var step := 0.02
	var y := y0
	while y <= y1:
		var row := ""
		var x := x0
		var first_open := 9.0
		var last_open := -9.0
		while x <= x1:
			var from := org + Vector3(x, y, -1.20)
			var to := org + Vector3(x, y, -3.20)
			var q := PhysicsRayQueryParameters3D.create(from, to)
			var h: Dictionary = space.intersect_ray(q)
			var is_open := true
			if not h.is_empty():
				var z: float = (h.position as Vector3).z - org.z
				# the front wall's own thickness band, from the parent's numbers
				if z > -2.4200 and z < -2.2600: is_open = false
			if is_open:
				first_open = minf(first_open, x)
				last_open = maxf(last_open, x)
				open_x.append(x)
				open_y.append(y)
			row += "." if is_open else "#"
			x += step
		rows[snappedf(y, 0.01)] = [row, first_open, last_open]
		y += 0.05
	print("H4 door scan: rows from y %.2f to %.2f, '.' open, '#' wall, x %.2f..%.2f at %.2f m steps" % [y0, y1, x0, x1, step])
	var prev := ""
	for yy in rows:
		var r: Array = rows[yy]
		if String(r[0]) == prev: continue
		prev = String(r[0])
		print("H4   y %5.2f  %s  open x %s" % [yy, String(r[0]), ("%.4f..%.4f" % [r[1], r[2]]) if r[1] < 9.0 else "none"])
	if open_x.is_empty():
		print("H4 door scan: nothing open"); return
	var minx: float = open_x.min(); var maxx: float = open_x.max()
	var miny: float = open_y.min(); var maxy: float = open_y.max()
	print("H4 door opening: x %.4f..%.4f (width %.4f), y %.4f..%.4f (height %.4f)" % [minx, maxx, maxx - minx, miny, maxy, maxy - miny])
	# is the wall filled above the head, and at what height does the fill start
	var space2 := shell.get_world_3d().direct_space_state
	var probe_y := maxy + 0.005
	var hit_y := -1.0
	while probe_y <= 3.30:
		var from := org + Vector3(0.0, probe_y, -1.20)
		var to := org + Vector3(0.0, probe_y, -3.20)
		var h2: Dictionary = space2.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if not h2.is_empty():
			var z2: float = (h2.position as Vector3).z - org.z
			if z2 > -2.4200 and z2 < -2.2600: hit_y = probe_y; break
		probe_y += 0.005
	if hit_y < 0.0:
		print("H4 above the head: NOTHING at x 0.0 up to y 3.30 - the slot is open to the top")
	else:
		print("H4 above the head: wall starts at y %.4f at x 0.0 (head %.4f, gap %.4f)" % [hit_y, maxy, hit_y - maxy])

# A window rectangle the parent gave us, sampled on a grid, on the wall plane named.
func _scan_wall(nm: String, org: Vector3, dir: Vector3, at: Vector3, zlo: float, zhi: float) -> void:
	var space := shell.get_world_3d().direct_space_state
	var solid := 0
	var open := 0
	var depth_lo := 9.0
	var depth_hi := -9.0
	var rects := []
	if nm == "front": rects = [[-2.7479, -1.4945, 1.1114, 2.2864]]
	elif nm == "east": rects = [[1.1114, 2.2864, 0, 0], [-1.2387, -0.0636, 0, 0]]
	else: rects = [[1.1114, 2.2864, 0, 0], [-1.2387, -0.0636, 0, 0]]
	for r in rects:
		var cx := 0.0
		var cz := 0.0
		if nm == "front": cx = (float(r[0]) + float(r[1])) * 0.5
		else: cz = (float(r[0]) + float(r[1])) * 0.5
		for dy in [1.35, 1.90, 2.45]:
			for d in [-0.3, 0.0, 0.3]:
				var p := Vector3.ZERO
				if nm == "front": p = Vector3(cx + d, dy, -1.20)
				elif nm == "east": p = Vector3(2.20, dy, cz + d)
				else: p = Vector3(-2.20, dy, cz + d)
				var h: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(org + p, org + p + dir * 3.0))
				if h.is_empty():
					open += 1
					continue
				var hit: Vector3 = (h.position as Vector3) - org
				var along: float = hit.z if nm == "front" else hit.x
				if along > zlo and along < zhi:
					solid += 1
					depth_lo = minf(depth_lo, along); depth_hi = maxf(depth_hi, along)
				else:
					open += 1
	print("H4 window %s: %d samples on wall, %d open (depth %.4f..%.4f)" % [nm, solid, open, depth_lo, depth_hi])

func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var bb: AABB = m3.global_transform * m3.mesh.get_aabb()
		if first: out = bb; first = false
		else: out = out.merge(bb)
	return out
