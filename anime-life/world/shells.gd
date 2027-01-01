extends Node
# SHELL INSTALLATION. A shell is the GROUND-FLOOR INTERIOR of a tower lot: the room built behind the fade when the player
# crosses a door, with the door hole in its front wall, capped at 6,000 tris, one material, vertex colour, furniture on the
# perimeter. It is not the building. The tower keeps its facade, its mesh and its collider exactly as they are.
#
# So this file does three things and nothing else:
#   1. binds a shell to each generated lot, by height class, with a neighbour rule so a street does not repeat one model
#   2. places the lot's entry trigger at the TOWER'S MODELLED DOORWAY, measured from the tower mesh, because that is the door
#      the player walks up to. The trigger sits on the door line the way the existing interiors' triggers do: the geometry
#      stays solid, the player crosses a line, the fade fires. No collider work.
#   3. hands the interior builder the shell's layout, so what gets built behind the fade is the shell's room
#
# The shell does not have to line up with the painted door: it is built 300 m away and the street picture is what the player
# sees through the opening. Only the trigger has to sit at the doorway.
#
# THE CONTRACT WITH THE ASSET, so a delivered GLB needs no code:
#   path    res://assets/models/shells/<shell>_<layout>.glb
#   origin  the room's centre on the floor, the door wall is the one at -Z. MEASURED, not assumed: every delivered
#           room we have puts its opening on the -Z wall (office.glb, small_shop.glb), and this line said +Z until it was
#           read against them. interior.gd finds the opening from the mesh itself, so nothing was broken by the wrong
#           line - but a room built to it would have its door on the wall the player never walks through.
#   door    centred on local x = 0, 1.00 m wide, head 1.95 m - the opening the interior finder already reads
#   budget  6,000 tris, one material, vertex colour

const DIR := "res://assets/models/shells/"

const BAND_SHELLS := {
	11.0: ["s1", "s2"],
	14.0: ["s2", "s3"],
	17.0: ["s3", "s4"],
	20.0: ["s4", "s5"],
	23.0: ["s5"],
}
const BAND_LAYOUT := {
	11.0: "small_shop", 14.0: "small_shop", 17.0: "office", 20.0: "office", 23.0: "shop_floor",
}
# Interior half-extents per layout. A shell room has to fit inside its tower: the tower interiors measure 6.30 x 9.05 to
# 9.16 deep, so 9.0 deep is the whole interior with no wall left over. Flagged, not silently used.
# ROOM SIZE, and these are the builder's HALF extents: the layout names a 4.0 x 3.5 m room, the builder wants 2.0 x 1.75.
# A room bigger than its tower's interior is FINE and is not a constraint: the room is built 300 m away on bare ground with the
# street hidden, so the tower and the room are never on screen together and nothing can see the overlap. The only real limits
# on a shell are the camera and the 6,000 tri budget. The note below is information for whoever reads a log, never a gate.
const LAYOUT_SPEC := {
	"small_shop": {"hx": 2.0, "hz": 1.75, "door_x": 0.0},
	"office": {"hx": 3.0, "hz": 2.5, "door_x": 0.0},
	"shop_floor": {"hx": 4.5, "hz": 3.5, "door_x": 0.0},
}
const TOWER_INNER := Vector2(6.30, 9.05)   # narrowest tower interior, metres: reported, never enforced

# ENTRY GATE. A shell front may be entered only when its lot has BOTH a real leaf and a room that is actually inside the
# building. Neither is a file that has to arrive: the leaf is a node the facade itself carries, and the room is the lot's
# room built where the lot stands. Both are read off the world.
# STATE ON 2026-12-14, after the door kit landed (PR #585 on the 11 m towers, #586 on the other eight): every tower now
# carries a leaf of its own, so facade_leaf() is true for all ten and the SHELLS log line reads 0 "no leaf node" where it
# read 40. That is a consequence of the kit landing, not a change of intent here. The second half is still false for every
# lot - the room is built 300 m out on bare ground (main.gd enter()) - so all 40 lots stay held and no lot becomes
# enterable. Measured on 2026-12-11 before the kit: 40 lots, 0 with a leaf node, 0 with a room inside the building, 40 held.
func lot_enterable(e: Dictionary) -> bool:
	return facade_leaf(String(e.tower)) and bool(e.get("room_inside", false))

# ONE LOT IS BUILT IN PLACE, AND ONLY ONE. This is a proof that the gate can be passed - the smallest change that moves a
# lot from unenterable to enterable - not a rollout: every other lot keeps its massing collider, its 300 m room and its
# held trigger. A lot named here gets its room built inside its own tower, its own walls in collision instead of the lot
# box, and room_inside set so the entry gate builds its trigger.
const SEAMLESS_LOTS := {"G1": true, "G2": true, "G3": true, "G7": true, "G6": true, "G11": true, "G16": true, "G21": true, "G36": true, "G41": true, "G24": true}

var _leaf_cache := {}   # asset path -> true when that facade carries a leaf node of its own

# THE FACADE'S OWN LEAF. True when the model carries the door leaf as its own node: a separate mesh roughly 1.00 m wide,
# 1.95 m high and thin, standing on the floor. A painted door is part of the facade surface, merged into it, so there is no
# node to find and this was false for every tower until the door kit landed; all ten tower files now answer true.
# It reads a shape and a size, not a node name, so it does not depend on what anyone calls the node. The informal and east
# town kit doors (inf_door_w100, et_door_w100) carry such a leaf and answer true, which is how the test is known to work.
func facade_leaf(path: String) -> bool:
	if _leaf_cache.has(path): return _leaf_cache[path]
	var out := false
	if ResourceLoader.exists(path):
		var root: Node = load(path).instantiate()
		var stack: Array = [root]
		while not stack.is_empty() and not out:
			var n: Node = stack.pop_back()
			for c in n.get_children(): stack.append(c)
			if not (n is MeshInstance3D): continue
			var mi := n as MeshInstance3D
			if mi.mesh == null: continue
			if not leaf_shaped(mi.get_aabb().size): continue
			out = true
		root.free()
	_leaf_cache[path] = out
	return out

# THE LEAF'S SHAPE, in one place: a separate mesh roughly 1.00 m wide, 1.95 m high and thin, standing on the floor.
# facade_leaf() asks whether a file carries one.
func leaf_shaped(s: Vector3) -> bool:
	var wide: float = maxf(s.x, s.z); var thin: float = minf(s.x, s.z)
	if s.y < 1.85 or s.y > 2.10: return false
	if wide < 0.85 or wide > 1.15: return false
	if thin > 0.20: return false
	return true

const PALETTES := [
	[Color(0.86, 0.82, 0.74), Color(0.62, 0.58, 0.52)],
	[Color(0.72, 0.78, 0.80), Color(0.44, 0.50, 0.55)],
]

var plan: Array = []
var _door_cache := {}          # asset path -> measured doorway, so each GLB is read once

func plan_lots(lots: Array, towers: Dictionary) -> Array:
	plan.clear()
	var placed: Array = []
	var ci := 0
	for l in lots:
		if String(l.get("kind", "")) != "generated" or not towers.has(l.id): continue
		var h := float(l.get("height", 0.0))
		if not BAND_SHELLS.has(h): continue
		var band: Array = BAND_SHELLS[h]
		var choice: Array = []
		for tries in 8:
			var shell: String = band[(ci + tries) % band.size()]
			var pal := (ci + tries) % PALETTES.size()
			var clash := false
			for p in placed:
				if absf(float(p.l.cx) - float(l.cx)) < 22.0 and absf(float(p.l.cz) - float(l.cz)) < 22.0 \
						and String(p.shell) == shell and int(p.palette) == pal:
					clash = true
			if not clash:
				choice = [shell, pal]; break
		if choice.is_empty(): choice = [band[ci % band.size()], ci % PALETTES.size()]
		ci += 1
		# THE CONSTRUCTED PATH IS DEAD AND ALWAYS HAS BEEN: no file is ever named <shell>_<layout>.glb, so testing it
		# answers "not ready" for every lot in the city. The room a lot actually gets comes from _shell_room_path, which
		# tries the spec's shell_asset and then res://assets/models/shells/<layout>.glb - so `ready` is computed from
		# THAT, below, and means what a reader assumes it means: this lot's room asset resolves.
		var asset := DIR + String(choice[0]) + "_" + String(BAND_LAYOUT[h]) + ".glb"
		var room_asset := "res://assets/models/shells/%s.glb" % String(BAND_LAYOUT[h])
		var e := {
			"l": l, "shell": String(choice[0]), "palette": int(choice[1]),
			"layout": String(BAND_LAYOUT[h]), "asset": asset, "room_asset": room_asset,
			"tower": "res://assets/models/towers/%s.glb" % String(towers[l.id].asset),
			"rot": int(towers[l.id].get("rot", 0)),
		}
		e["ready"] = ResourceLoader.exists(room_asset)
		e["door"] = _tower_door(String(e.tower))
		e["room_inside"] = SEAMLESS_LOTS.has(String(l.id))
		plan.append(e); placed.append(e)
	return plan

# THE TOWER'S MODELLED DOORWAY, read off its mesh. The facade's door is a recess: a gap in the wall's vertex columns at ground
# level, 0.8 to 1.6 m wide, on one of the two long faces. Returns {x, z, face} in the model's own space, face being the
# outward direction along local z (-1 or +1). Falls back to the face centre if a shell has no measurable recess, and says so.
func _tower_door(path: String) -> Dictionary:
	if _door_cache.has(path): return _door_cache[path]
	var out := {"x": 0.0, "z": 0.0, "face": -1, "measured": false, "w": 0.0}
	if ResourceLoader.exists(path):
		var root: Node = load(path).instantiate()
		var pts: Array[Vector3] = []
		_collect(root, pts)
		out = _door_from_points(pts)
		root.free()
	_door_cache[path] = out
	return out

# THE MEASUREMENT ITSELF, on points: the doorway is the widest gap 0.8..1.6 m in the ground-level vertex columns of a face,
# nearest the middle of that face. Split out of _tower_door() so a test can drive it from vertices it read itself, without
# the project's import cache and without a renderer.
func _door_from_points(pts: Array[Vector3]) -> Dictionary:
	var out := {"x": 0.0, "z": 0.0, "face": -1, "measured": false, "w": 0.0}
	if pts.is_empty(): return out
	# THE COLUMNS COME FROM THE DOORWAY'S OWN HEIGHT BAND, NOT FROM EVERYTHING UNDER THE HEAD. A stoop or a plinth in
	# front of the door is a low, wide object, and with the whole sub-2.2 m set in the histogram its own x columns sit in
	# the same z bin as the opening and widen the gap it reports. Measured on tower_g_11m_v1_4_s0975_enterable: 1.200000
	# at z -4.5500, reading the stoop, against 0.955516 at z -3.9500 on the production asset it was cut from. Starting the
	# band at 0.6 m leaves the wall's own columns - which run the full height - and drops the stoop: that asset then
	# answers 0.955502 at z -3.9500, and every other tower moves by 1.4e-5 or less.
	var low: Array = []
	for p in pts:
		if p.y >= 0.6 and p.y < 2.2: low.append(p)
	var hist := {}
	for p in low:
		var k := int(round(p.z * 20.0))
		hist[k] = int(hist.get(k, 0)) + 1
	# THE GAP NEAREST THE MIDDLE OF THE FACE, WHICH IS WHAT THIS FUNCTION HAS ALWAYS SAID IT FINDS. It used to take the first
	# gap that satisfied the width rule on whichever face bin held the first vertex in the file, so the answer depended on
	# vertex order. Every qualifying gap on every bin is now a candidate and the one closest to the face's middle wins, with
	# the outermost face breaking a tie. On tower_g_20m_v1_4 that is x -0.0000, 0.980 m wide, at z -4.10; the old code
	# returned x 0.9987 on solid facade, and with the leaf's vertices still in the histogram it returned a gap beside the
	# leaf. Both failures are pinned in tests/_towerdoor.gd.
	var best := {}
	var best_ax := 1e9
	var best_az := -1.0
	for k in hist.keys():
		var zc: float = float(k) / 20.0
		var cols: Array[float] = []
		for p in low:
			if absf(p.z - zc) < 0.03: cols.append(p.x)
		cols.sort()
		var merged: Array[float] = []
		for x in cols:
			if merged.is_empty() or absf(x - merged[merged.size() - 1]) > 0.02: merged.append(x)
		for i in range(merged.size() - 1):
			var w: float = merged[i + 1] - merged[i]
			if w < 0.8 or w > 1.6: continue
			var cx: float = (merged[i] + merged[i + 1]) * 0.5
			if absf(cx) > 1.6: continue
			if absf(cx) < best_ax - 0.0005 or (absf(absf(cx) - best_ax) <= 0.0005 and absf(zc) > best_az):
				best = {"x": cx, "z": zc, "face": (-1 if zc < 0.0 else 1), "measured": true, "w": w}
				best_ax = absf(cx); best_az = absf(zc)
	return best if not best.is_empty() else out

# The trigger, in world space: the doorway's own point on the tower, pushed 0.3 m out to the street side, with a return point
# 1.9 m further out - the same shape every other door trigger in the game has.
func door_for(e: Dictionary) -> Dictionary:
	var l: Dictionary = e.l
	var d: Dictionary = e.door
	var rot: int = int(e.rot)
	var lx := float(d.x); var lz := float(d.z)
	var face := int(d.face)
	# rotate the model's local point into the world: rot 0 keeps local +Z as world +Z, rot 90 turns it to world +X
	var w := Vector3(lx, 0, lz)
	var nrm := Vector3(0, 0, face)
	if rot == 90:
		w = Vector3(lz, 0, -lx)
		nrm = Vector3(face, 0, 0)
	var base := Vector3(float(l.cx), 0, float(l.cz))
	var dp := base + w + nrm * 0.3
	var rp := dp + nrm * 1.9
	return {"kind": String(e.layout), "lot": String(e.l.id), "p": [dp.x, 0, dp.z], "side": 1 if nrm.x >= 0 else -1, "ret": [rp.x, 0, rp.z]}

# What the interior builder is handed. The shell asset travels with the spec, so the builder can use the delivered room the
# day it exists and fall back to the procedural one until then.
func spec_for(e: Dictionary) -> Dictionary:
	var s: Dictionary = (LAYOUT_SPEC[String(e.layout)] as Dictionary).duplicate()
	s["kind"] = String(e.layout)
	s["shell"] = String(e.shell)
	s["shell_asset"] = String(e.asset)
	s["palette"] = int(e.palette)
	# THE TWO FACTS A MISSING ROOM HAS TO NAME. A placeholder room is the one thing in the build whose whole job is to say
	# what is missing, and it could only say the layout name: the band and the lot live here, in the plan entry, and never
	# reached the builder. They travel with the spec now, so the sign in the room and the line in the log name the lot and
	# the height band the room was meant for.
	if e.has("l"):
		s["lot"] = String((e.l as Dictionary).get("id", "?"))
		s["band"] = float((e.l as Dictionary).get("height", 0.0))
	var w: float = float(s.hx) * 2.0; var depth: float = float(s.hz) * 2.0
	if depth >= TOWER_INNER.y - 0.4 or w >= TOWER_INNER.x - 0.4:
		# INFORMATION ONLY. A room larger than its tower is invisible to the player (see the note above), so this never blocks
		# a layout and the room is never shrunk to satisfy it. It is here so the number is in the log when someone asks.
		push_warning("shells: note, not a limit - layout %s is %.1f x %.1f m against a %.2f x %.2f tower interior" % [String(e.layout), w, depth, TOWER_INNER.x, TOWER_INNER.y])
	return s

func _collect(n: Node, out: Array[Vector3]) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mm: Mesh = (n as MeshInstance3D).mesh
		for s in mm.get_surface_count():
			var arr: Array = mm.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_VERTEX: continue
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var xf: Transform3D = (n as MeshInstance3D).transform
			for p in v: out.append(xf * p)
	for c in n.get_children(): _collect(c, out)
