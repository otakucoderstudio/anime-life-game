extends Node3D
# Rail B2 underground, PR 1: north portal, ramp, cover tunnel, S1 platform hall. Data: data/rail_b2.json.
# Pieces are Hotaru's metro kit v1.1 and station set v2 (see assets/models/rail/CREDITS.txt). Track at x = data.x, running along Z.
const DIR := "res://assets/models/rail/"
var xt := 18.0
var rail_y := -5.55
var stats := {"nodes": 0, "tris": 0}
var track_pts: Array = []
var hide_above := false   # closed underground pieces (the jog): not drawn while the player is above ground, saves draws at the street
var _pl: Node3D
var _pp: Node3D   # parent for placed pieces (default self)
var ug: Node3D   # underground-only group, hidden while the player is above ground
var _acc := 0.0

# slab rectangles [x0, x1, z0, z1] minus the rail corridor holes of data/rail_b2.json
static func slab_rects(base: Array) -> Array:
	var rj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_b2.json"))
	var rects := [base]
	var allh: Array = rj.holes.duplicate()
	allh.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_south.json")).holes)
	allh.append([-9.5, -7.1, 14.5, 18.5])   # S2 kiosk v2 stair opening (kiosk at -8.3, 18.5, yaw 90)
	allh.append([8.5, 10.9, -71.0, -67.0])   # S1 kiosk v2 stair opening (kiosk at 9.7, -67, yaw 90): ground slab and its collider skip it
	for h in allh:
		var nr := []
		for r in rects:
			if h[1] <= r[0] or h[0] >= r[1] or h[3] <= r[2] or h[2] >= r[3]: nr.append(r); continue
			if h[2] > r[2]: nr.append([r[0], r[1], r[2], h[2]])
			if h[3] < r[3]: nr.append([r[0], r[1], h[3], r[3]])
			var z0: float = maxf(r[2], h[2]); var z1: float = minf(r[3], h[3])
			if h[0] > r[0]: nr.append([r[0], h[0], z0, z1])
			if h[1] < r[1]: nr.append([h[1], r[1], z0, z1])
		rects = nr
	return rects   # connectivity: [z_from, z_to, kind] per consecutive piece

func build() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_b2.json"))
	xt = j.x; rail_y = j.rail_y
	var body := StaticBody3D.new(); body.name = "RailBody"; add_child(body)
	var pz: float = j.portal_face_z; var rt: float = j.ramp_top_z; var rb: float = j.ramp_bottom_z
	_piece("metro_tunnel_portal_ramp", Vector3(xt, 0, pz), 0.0, 70.0)
	# ramp piece squashed along z to the shorter run (rt..rb) and lowered 0.55 so its roof is under the street at rb
	_piece("metro_ramp_25", Vector3(xt, rail_y + 5.0, rt), 0.0, 40.0, Vector3(1, 1, (rb - rt) / 25.0))
	track_pts.append([pz, rt, "portal"]); track_pts.append([rt, rb, "ramp"])
	_ramp_colliders(body, rt, rb)
	var zc: float = j.tunnel_modules_z[0]
	# Hotaru's 5.75 m filler tunnel (mfiller v1) stretched 1.174x along z to close the 6.75 m between the ramp bottom and the 20 m module
	var fz1: float = zc - 10.0
	_level_colliders(body, rb, fz1); track_pts.append([rb, fz1, "filler"])
	_piece("metro_tunnel_5_75", Vector3(xt, rail_y, (rb + fz1) / 2.0), 0.0, 24.0, Vector3(1, 1, (fz1 - rb) / 5.75))
	for z in j.tunnel_modules_z:
		_piece("metro_tunnel_20", Vector3(xt, rail_y, z), 0.0, 24.0)
		_level_colliders(body, z - 10.0, z + 10.0)
		track_pts.append([z - 10.0, z + 10.0, "tunnel"])
	var s1: float = j.s1_center_z; var hh: float = j.s1_half
	# platform hall: file X is the long axis; yaw -90 turns it along +Z; its track sits at file z=-1.8 so shift x by +1.8
	_piece("rail_station_ug_platform_36_door_s1", Vector3(xt - 1.8, rail_y, s1), -90.0, 26.0)
	_hall_colliders(body, s1, hh, [], [-68.4, -66.0, -4.0, -1.4])   # doorway to the S1 kiosk stair (shared wall at x 10.7..11.2)
	track_pts.append([s1 - hh, s1 + hh, "station"])
	# S1 kiosk v2 stand-in (Hotaru rail_station_ug_kiosk_v2) at the proposed spot (9.7, 0, -67) yaw 90, with her v1 colliders (same bounds) and the v2 U-stair in its shaft
	_kiosk(body, Vector3(9.7, 0.0, -67.0), 90.0)
	_piece("rail_station_ug_doorframe", Vector3(10.86, -4.0, -67.2), 0.0, 14.0)   # Hotaru doorframe v1 (preview), colliders equal the cuts above
	_stair(body, j.stair)
	_enclosure(s1, false)
	if j.has("climb"): _climb(body, j.climb)
	_south_cap(body, s1, hh)

func _piece(nm: String, pos: Vector3, yaw: float, vis: float, scl := Vector3.ONE) -> void:
	var ps = load(DIR + nm + ".glb")
	if ps == null: push_error("rail: missing " + nm); return
	var n: Node3D = ps.instantiate(); n.position = pos; n.rotation_degrees.y = yaw; n.scale = scl; n.name = nm
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = vis; gi.visibility_range_end_margin = 5.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null: stats.tris += 1
	(_pp if _pp != null else self).add_child(n); stats.nodes += 1

func _box(body: StaticBody3D, c: Vector3, sz: Vector3, rot_x := 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = sz; cs.shape = b
	cs.position = c; cs.rotation.x = rot_x; body.add_child(cs)
	return cs

# level run between z0 and z1: floor, two side walls at clear width 6.0, roof at ground level
func _level_colliders(body: StaticBody3D, z0: float, z1: float) -> void:
	var len: float = z1 - z0; var zm: float = (z0 + z1) / 2.0
	_box(body, Vector3(xt, rail_y - 0.3, zm), Vector3(7.5, 0.6, len))
	_box(body, Vector3(xt - 3.375, rail_y + 2.6, zm), Vector3(0.75, 5.2, len))
	_box(body, Vector3(xt + 3.375, rail_y + 2.6, zm), Vector3(0.75, 5.2, len))
	_box(body, Vector3(xt, rail_y + 4.95, zm), Vector3(7.5, 0.5, len))

# platform hall (file X long axis -> world Z, file z -> world x mirrored): floor, platform block, side walls, roof, end walls with the 6.0 x 4.6 bore on the north end
func _hall_colliders(body: StaticBody3D, zc: float, half: float, hole_in := [], door := [], roof_hole := true) -> void:
	var x0 := xt - 1.8 - 5.5; var x1 := xt - 1.8 + 5.5; var len: float = half * 2.0
	_box(body, Vector3((x0 + x1) / 2.0, rail_y - 0.3, zc), Vector3(x1 - x0, 0.6, len))
	var px0 := xt - 1.8 - 5.0; var px1 := xt - 1.8 + 0.065
	_box(body, Vector3((px0 + px1) / 2.0, rail_y + 0.775, zc), Vector3(px1 - px0, 1.55, len - 0.5))
	if door.size() == 4:   # doorway [z0, z1, y0, y1] in the west wall: wall below the sill and above the lintel stay
		var wz0: float = zc - half; var wz1: float = zc + half
		_box(body, Vector3(x0 + 0.25, rail_y + 2.5, (wz0 + door[0]) / 2.0), Vector3(0.5, 5.0, door[0] - wz0))
		_box(body, Vector3(x0 + 0.25, rail_y + 2.5, (door[1] + wz1) / 2.0), Vector3(0.5, 5.0, wz1 - door[1]))
		var wy0: float = rail_y - 0.0; var wy1: float = rail_y + 5.0
		_box(body, Vector3(x0 + 0.25, (wy0 + door[2]) / 2.0, (door[0] + door[1]) / 2.0), Vector3(0.5, door[2] - wy0, door[1] - door[0]))
		_box(body, Vector3(x0 + 0.25, (door[3] + wy1) / 2.0, (door[0] + door[1]) / 2.0), Vector3(0.5, wy1 - door[3], door[1] - door[0]))
	else:
		_box(body, Vector3(x0 + 0.25, rail_y + 2.5, zc), Vector3(0.5, 5.0, len))
	_box(body, Vector3(x1 - 0.25, rail_y + 2.5, zc), Vector3(0.5, 5.0, len))
	var hole: Array = hole_in if not hole_in.is_empty() else JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_b2.json")).stair.hole   # stair opening through the roof
	var rr := [[x0, x1, zc - half, zc + half]] if not roof_hole else [[x0, x1, zc - half, hole[2]], [x0, x1, hole[3], zc + half], [x0, hole[0], hole[2], hole[3]], [hole[1], x1, hole[2], hole[3]]]
	for r in rr:   # roof collider top at street level (the visual roof pokes 0.5 m above it)
		_box(body, Vector3((r[0] + r[1]) / 2.0, rail_y + 5.3, (r[2] + r[3]) / 2.0), Vector3(r[1] - r[0], 0.5, r[3] - r[2]))   # top y 0.0 = street level (was -0.55)
	var zn: float = zc - half + 0.125
	_box(body, Vector3((x0 + xt - 3.0) / 2.0, rail_y + 2.5, zn), Vector3(xt - 3.0 - x0, 5.0, 0.25))
	_box(body, Vector3((xt + 3.0 + x1) / 2.0, rail_y + 2.5, zn), Vector3(x1 - xt - 3.0, 5.0, 0.25))
	_box(body, Vector3(xt, rail_y + 4.8, zn), Vector3(6.0, 0.4, 0.25))

# South end of the S1 hall, mirrored from the north end: wall panels either side of the 6 m jog bore, plus the lintel over it.
# The platform deck runs x 11.2..16.3 but the jog tunnel is only x 15.1..20.9, so the west 4 m of the deck ended in an
# open pit 5.5 m under the street: a player walking off the south edge there fell out of the world.
func _south_cap(body: StaticBody3D, zc: float, half: float) -> void:
	var x0 := xt - 1.8 - 5.5; var x1 := xt - 1.8 + 5.5
	var zs: float = zc + half - 0.125
	var parts := [[Vector3((x0 + xt - 3.0) / 2.0, rail_y + 2.5, zs), Vector3(xt - 3.0 - x0, 5.0, 0.25)],
		[Vector3((xt + 3.0 + x1) / 2.0, rail_y + 2.5, zs), Vector3(x1 - xt - 3.0, 5.0, 0.25)],
		[Vector3(xt, rail_y + 4.8, zs), Vector3(6.0, 0.4, 0.25)]]
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.17, 0.17, 0.18); mat.roughness = 0.95
	for p in parts:
		_box(body, p[0], p[1])
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = p[1]; mi.mesh = bm
		mi.material_override = mat; mi.position = p[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _ramp_colliders(body: StaticBody3D, zt: float, zb: float) -> void:
	var dz: float = zb - zt; var dy: float = -rail_y   # drop, positive
	var ang: float = atan2(dy, dz)   # positive rotation about X tilts +Z downward
	var length: float = sqrt(dz * dz + dy * dy)
	var mid := Vector3(xt, rail_y / 2.0, (zt + zb) / 2.0)
	var up := Vector3(0, cos(ang), sin(ang))
	_box(body, mid - up * 0.3, Vector3(7.5, 0.6, length), ang)
	_box(body, mid + up * 2.6 + Vector3(-3.375, 0, 0), Vector3(0.75, 5.2, length), ang)
	_box(body, mid + up * 2.6 + Vector3(3.375, 0, 0), Vector3(0.75, 5.2, length), ang)
	_box(body, mid + up * 4.95, Vector3(7.5, 0.5, length), ang)

# S1 stair (Hotaru S1 access v1.2): U-stair 4.9 (x) x 4.2 (z), 4.0 m rise, two 2.0 m flights at 33.7 deg, origin at the platform floor, front = -X.
# Flight A (z +1.05) climbs +x from x -2.2 to the mid landing, flight B (z -1.05) climbs back to the street at x -2.2. Colliders from Hotaru's s1_colliders.json.
func _stair(body: StaticBody3D, st: Dictionary) -> void:
	var o := Vector3(st.origin[0], st.origin[1], st.origin[2])
	_piece("rail_station_ug_stair", o, 0.0, 22.0)
	_ramp(body, o, Vector3(-2.2, 0.0, 1.05), Vector3(0.8, 2.0, 1.05), 1.7)
	_ramp(body, o, Vector3(0.8, 2.0, -1.05), Vector3(-2.2, 4.0, -1.05), 1.7)
	_box(body, o + Vector3(1.5, 1.95, 0.0), Vector3(1.4, 0.1, 3.8))   # mid landing, top at y 2.0
	_box(body, o + Vector3(0, 2.0, 2.0), Vector3(4.9, 4.0, 0.2))
	_box(body, o + Vector3(0, 2.0, -2.0), Vector3(4.9, 4.0, 0.2))
	_box(body, o + Vector3(2.35, 2.0, 0.0), Vector3(0.2, 4.0, 3.8))
	# street pavilion over the stair opening (open front at -X), with Hotaru's guard rails and columns
	_piece("s1_entrance_pavilion", Vector3(o.x, 0.0, o.z), 0.0, 60.0)
	_box(body, Vector3(o.x, 0.55, o.z + 2.0), Vector3(4.9, 1.1, 0.2))
	_box(body, Vector3(o.x, 0.55, o.z - 2.0), Vector3(4.9, 1.1, 0.2))
	_box(body, Vector3(o.x + 2.35, 0.55, o.z), Vector3(0.2, 1.1, 3.8))
	for c in [[2.31, 1.96], [-2.31, 1.96], [2.31, -1.96], [-2.31, -1.96]]:
		_box(body, Vector3(o.x + c[0], 1.7, o.z + c[1]), Vector3(0.26, 3.4, 0.26))

# Kiosk v2 + stair v2 (same origin and yaw). The stair GLB sits 4 m below grade; its walk surface was measured from the mesh (ray probe): flight 1 at local z +0.6
# rises along +x (y = 0.05 + 0.941 x, x 0..2.7), landing x 2.7..4.0 top y 2.5, flight 2 at z -0.6 climbs back along -x (y = 4.89 - 0.95 x, x 2.6..0.6), top y 4.23 (grade -4 + 4.23 = +0.23).
func _kiosk(body: StaticBody3D, o: Vector3, yaw: float) -> void:
	_piece("rail_station_ug_kiosk_v3", o, yaw, 60.0)   # v3 = v2 with the shaft east wall doorway cut (same nodes, animation, colliders)
	_kit_boxes(body, "rail_station_ug_kiosk_v2", o, yaw, false, [-1.0, 1.4, -4.0, -1.4])
	var k := get_child(get_child_count() - 1)
	for c in get_children():
		if c.name == "rail_station_ug_kiosk_v3": k = c
	for ap in k.find_children("*", "AnimationPlayer", true, false):
		(ap as AnimationPlayer).play("doors_open"); (ap as AnimationPlayer).seek(1.0, true); (ap as AnimationPlayer).pause()   # shutter retracted into the shaft (always open)
	_piece("rail_station_ug_stair_v2", o + Vector3(0, -4.0, 0), yaw, 22.0)
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), o + Vector3(0, -4.0, 0))
	_wramp(body, xf, Vector2(0.0, 0.05), Vector2(2.7, 2.59), 0.6, 1.0)
	_wbox(body, xf, Vector3(3.35, 2.4, 0.0), Vector3(1.3, 0.2, 2.4))
	_wramp(body, xf, Vector2(2.7, 2.30), Vector2(0.55, 4.28), -0.6, 1.0)
	_wbox(body, xf, Vector3(-0.65, 4.13, 0.0), Vector3(3.1, 0.2, 2.2))   # top landing toward the kiosk floor, runs to x 0.9 so it meets flight 2 (it used to stop at 0.2: a 0.6 m hole to the shaft floor)
	_wbox(body, xf, Vector3(1.55, -0.1, 0.0), Vector3(5.1, 0.2, 2.4))   # shaft floor at the stair foot, local x -1.0..4.1 so it also runs under the hall doorway (n51: it used to start at -0.3)
	_wbox(body, xf, Vector3(2.7, 2.0, 1.15), Vector3(2.6, 4.0, 0.1))   # stair side wall on the hall side, starts after the doorway (local x 1.4..4.0)
	_wbox(body, xf, Vector3(1.9, 2.0, -1.15), Vector3(4.2, 4.0, 0.1))

func _wbox(body: StaticBody3D, xf: Transform3D, c: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz; cs.shape = bx
	cs.transform = xf * Transform3D(Basis.IDENTITY, c); body.add_child(cs)

# ramp along local x from (xa, ya) to (xb, yb) at lane z, top surface on the line
func _wramp(body: StaticBody3D, xf: Transform3D, a: Vector2, b: Vector2, z: float, w: float) -> void:
	var d := b - a; var ang := atan2(d.y, d.x); var len := d.length()
	var rb := Basis(Vector3(0, 0, 1), ang)
	var mid := Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z) - rb.y * 0.1
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(len, 0.2, w); cs.shape = bx
	cs.transform = xf * Transform3D(rb, mid); body.add_child(cs)

# The S2 hall lies under Main Street, so its stair pavilion stands on the roadway. It now sits on a raised paved island (sidewalk colour, one mesh, one draw)
# with a 0.5 m curb on the open sides, so it reads as a street island with traffic keeping to the east lanes. No traffic route runs here (data in traffic.gd stops at z 4).
func _island(body: StaticBody3D, cx: float, cz: float, sx: float, sz: float) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(sx, 0.12, sz); mi.mesh = bm
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.80, 0.76, 0.72); mi.material_override = mat
	mi.position = Vector3(cx, 0.06, cz); mi.name = "StationIsland"; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); stats.nodes += 1
	var ce := Color(0.72, 0.70, 0.68)
	for e in [[1.0, 0.0], [0.0, -1.0], [0.0, 1.0]]:   # east end, north end, south end; the west side meets the sidewalk
		var c := MeshInstance3D.new(); var cm := BoxMesh.new()
		cm.size = Vector3(0.4, 0.5, sz) if e[0] != 0.0 else Vector3(sx, 0.5, 0.4)
		c.mesh = cm; var m2 := StandardMaterial3D.new(); m2.albedo_color = ce; c.material_override = m2
		c.position = Vector3(cx + e[0] * (sx / 2.0 - 0.2), 0.25, cz + e[1] * (sz / 2.0 - 0.2)); c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c); stats.nodes += 1
		_box(body, c.position, cm.size)

# a sloped walkway box from stair-local point a to b (x along the run), width across z
func _ramp(body: StaticBody3D, o: Vector3, a: Vector3, b: Vector3, width: float) -> void:
	if b.x < a.x:   # the angle math needs a on the low-x side
		var tmp := a; a = b; b = tmp
	var d := b - a; var run: float = absf(d.x); var length: float = sqrt(d.x * d.x + d.y * d.y)
	var ang: float = atan2(d.y, d.x)   # rotation about Z lifts +x for positive angle
	var mid := o + (a + b) / 2.0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(length, 0.3, width); cs.shape = bx
	cs.position = mid - Vector3(0, 0.15 * cos(ang), 0); cs.rotation.z = ang; body.add_child(cs)

# Hotaru S1 climb v2 (rail_platform_climb_v2.glb, 0.90 x 3.30 m, rise 1.55): from the track bed up to the platform deck along the platform face.
# Colliders from his s1_climb_v2_colliders.json: one ramp run (bottom z +1.65 local, top z -1.05, 29.9 deg) and the landing box (z -1.05..-1.65, top at the deck).
func _climb(body: StaticBody3D, c: Dictionary) -> void:
	var o := Vector3(c.origin[0], c.origin[1], c.origin[2]); var yaw: float = float(c.yaw)
	_piece("rail_platform_climb_v2", o, yaw, 30.0)
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), o)
	var a := Vector3(0, 0.0, 1.65); var b := Vector3(0, 1.55, -1.05)
	var d := b - a; var length: float = d.length(); var ang: float = atan2(d.y, -d.z)
	var up := Vector3(0, cos(ang), sin(ang))
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.9, 0.3, length); cs.shape = bx
	cs.transform = xf * Transform3D(Basis(Vector3.RIGHT, ang), (a + b) / 2.0 - up * 0.15); body.add_child(cs)
	var ls := CollisionShape3D.new(); var lb := BoxShape3D.new(); lb.size = Vector3(0.9, 0.1, 0.6); ls.shape = lb
	ls.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.5, -1.35)); body.add_child(ls)
	# end guard rail across the far end of the landing (Hotaru v2.1 collider: center [0, 2.04, -1.65], size [0.9, 0.99, 0.07])
	var gs := CollisionShape3D.new(); var gb := BoxShape3D.new(); gb.size = Vector3(0.9, 0.99, 0.07); gs.shape = gb
	gs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.04, -1.65)); body.add_child(gs)

# Hotaru S1 enclosure v1 (visual only, hall-local frame: same transform as the hall mesh). The existing hall floor box and the
# south end plug box already cover both pieces for collision. The south cap is its own node so it can be removed when a tunnel connects south.
func _enclosure(s1: float, cap := true) -> void:
	var o := Vector3(xt - 1.8, rail_y, s1)
	_piece("s1_hall_floor_strip", o, -90.0, 40.0)
	if cap: _piece("s1_hall_south_cap", o, -90.0, 45.0)
	_piece("s1_hall_roof_A_prep", o, -90.0, 28.0)   # Hotaru roof v1.1: top -0.05 / underside -0.45 matches the existing hall roof slabs
	_piece("s1_hall_roof_B_prep", o, -90.0, 28.0)

# ---- south half (mixed route, Marwan 2026-12-02): S2 hall at x 0, south portal + ramp, at-grade track, Av5 level crossing, dip, left curve. Data: data/rail_south.json.
# Heights: rail_y -5.55 everywhere; Hotaru's v3 rows are 0.25 higher up, so kit rows below are his y + 0.25.
func build_south() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_south.json"))
	xt = j.x; rail_y = j.rail_y
	var body := StaticBody3D.new(); body.name = "RailSouthBody"; add_child(body)
	var s2: float = j.s2_center_z; var hh: float = j.s2_half
	_piece("rail_station_ug_platform_36_door_s2", Vector3(xt - 1.8, rail_y, s2), -90.0, 26.0)
	_hall_colliders(body, s2, hh, j.stair.hole, [17.1, 19.5, -4.0, -1.4], false)   # doorway to the S2 kiosk stair, shared west wall x -7.3..-6.8
	_kiosk(body, Vector3(-8.3, 0.0, 18.5), 90.0)
	_piece("rail_station_ug_doorframe", Vector3(-7.0, -4.0, 18.3), 0.0, 14.0)   # S1 kiosk v2 mirrored to the west side; replaces the old stair and island
	_climb(body, j.climb)
	_enclosure(s2, false)
	# south portal face + ramp up to street level (kit ramp piece yaw 90: local +X runs toward -Z)
	var pz: float = j.south_ramp.portal_z; var tz: float = j.south_ramp.top_z
	_piece("rail_portal_face", Vector3(xt, rail_y, pz), 90.0, 70.0)
	_kit_boxes(body, "rail_portal_face", Vector3(xt, rail_y, pz), 90.0)
	_piece("rail_ramp_25", Vector3(xt, rail_y + 5.0, tz), 90.0, 70.0)
	_kit_boxes(body, "rail_ramp_25", Vector3(xt, rail_y + 5.0, tz), 90.0, true)
	_slope_floor(body, pz + 0.25, rail_y, tz, -0.05)
	for g in j.grade: _piece(g[0], Vector3(g[1], g[2], g[3]), g[4], 90.0, Vector3(g[5], 1.0, 1.0) if g.size() > 5 else Vector3.ONE)   # n51: crossing centred on Av5 (z 100); optional 6th value scales the piece along the track
	# dip: ramp down (yaw 270: local +X runs toward +Z), portal face at its bottom
	var d: Dictionary = j.dip
	_piece("rail_ramp_25", Vector3(xt, rail_y + 5.0, d.top_z), 270.0, 70.0)
	_kit_boxes(body, "rail_ramp_25", Vector3(xt, rail_y + 5.0, d.top_z), 270.0, true)
	_piece("rail_portal_face", Vector3(xt, rail_y, d.portal_z), 270.0, 70.0)
	_kit_boxes(body, "rail_portal_face", Vector3(xt, rail_y, d.portal_z), 270.0)
	_slope_floor(body, d.top_z, -0.05, d.portal_z - 0.25, rail_y)
	# left curve: shell + track at the settled transforms, concave collider from the shell mesh
	var c: Dictionary = j.curve
	# n51: straight tunnel from the dip portal to the curve (curve_dz m), so the east leg runs clear of the airport
	var cdz: float = j.get("curve_dz", 0.0)
	if cdz > 0.0:
		var tz0: float = d.portal_z; var tz1: float = tz0 + cdz
		_piece("rail_tunnel_20_v2", Vector3(xt, rail_y, tz0 + cdz / 2.0), 90.0, 60.0, Vector3(cdz / 20.0, 1.0, 1.0))
		var tl: float = tz1 - tz0; var tzm: float = (tz0 + tz1) / 2.0
		_box(body, Vector3(xt, rail_y - 0.3, tzm), Vector3(7.5, 0.6, tl))
		_box(body, Vector3(xt - 3.375, rail_y + 2.6, tzm), Vector3(0.75, 5.2, tl))
		_box(body, Vector3(xt + 3.375, rail_y + 2.6, tzm), Vector3(0.75, 5.2, tl))
		_box(body, Vector3(xt, rail_y + 4.95, tzm), Vector3(7.5, 0.5, tl))
	_piece("rail_tunnel_curve90_L", Vector3(c.shell[0], c.shell[1], c.shell[2]), c.shell[3], 60.0)
	_piece("rail_track_curve90_L", Vector3(c.track[0], c.track[1], c.track[2]), c.track[3], 60.0)
	var sh: Node3D = get_child(get_child_count() - 2) as Node3D
	for mi in sh.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var cs := CollisionShape3D.new(); cs.shape = m.mesh.create_trimesh_shape()
		cs.transform = sh.transform * m.transform; body.add_child(cs)
	# floor under the curve (the shell has none) and a plug at the east end until the east leg is installed
	var fl := Vector3(c.shell[0], c.shell[1], c.shell[2])
	_arc_boxes(body, Vector2(0.0, fl.z), 0.0, 1.0, 14.0, PI / 2.0, 12, 7.5, rail_y - 0.3, 0.6)
	_arc_boxes(body, Vector2(0.0, fl.z), 0.0, 1.0, 14.0, PI / 2.0, 12, 9.0, rail_y + 5.3, 0.5)
	# ground cap over the curve's far-field hole: the hole rect is wider than the curve roof, so beside the roof it was an open pit with no floor (the player fell under the world at x -3.8..4, z 150..157). Top -0.1, below the roof top.
	var cap_cs := CollisionShape3D.new(); var cap_bx := BoxShape3D.new(); cap_bx.size = Vector3(18.8, 0.3, 17.8); cap_cs.shape = cap_bx
	cap_cs.position = Vector3(5.6, -0.25, 147.8 + float(j.get("curve_dz", 0.0))); body.add_child(cap_cs)
	var cap_mi := MeshInstance3D.new(); var cap_m := BoxMesh.new(); cap_m.size = Vector3(18.8, 0.3, 17.8); cap_mi.mesh = cap_m
	var cap_mat := StandardMaterial3D.new(); cap_mat.albedo_color = Color(0.6, 0.82, 0.55); cap_mat.roughness = 1.0; cap_mi.material_override = cap_mat
	cap_mi.position = cap_cs.position; add_child(cap_mi)

# piece-local collider boxes (docs/hotaru colliders-v6 json) moved by the piece transform; skip_floor drops nothing (these have no floors)
func _kit_boxes(body: StaticBody3D, piece: String, pos: Vector3, yaw: float, _ramp := false, door := []) -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_colliders/" + piece + ".colliders.json"))
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	for b in doc[piece].boxes:
		var c := Vector3(b.center[0], b.center[1], b.center[2]); var sz := Vector3(b.size[0], b.size[1], b.size[2])
		# doorway [lx0, lx1, y0, y1] (piece-local x, world-height y) cut through boxes of the +z shaft wall (centre z > 0.9) that span it
		if door.size() == 4 and c.z > 0.9 and c.y - sz.y / 2.0 < door[2] and c.y + sz.y / 2.0 > door[3] and c.x - sz.x / 2.0 < door[1] and c.x + sz.x / 2.0 > door[0]:
			var x0: float = c.x - sz.x / 2.0; var x1: float = c.x + sz.x / 2.0; var y0: float = c.y - sz.y / 2.0; var y1: float = c.y + sz.y / 2.0
			if door[0] > x0: _kbox(body, xf, Vector3((x0 + door[0]) / 2.0, c.y, c.z), Vector3(door[0] - x0, sz.y, sz.z))
			if door[1] < x1: _kbox(body, xf, Vector3((door[1] + x1) / 2.0, c.y, c.z), Vector3(x1 - door[1], sz.y, sz.z))
			var dx0: float = maxf(x0, door[0]); var dx1: float = minf(x1, door[1])
			_kbox(body, xf, Vector3((dx0 + dx1) / 2.0, (y0 + door[2]) / 2.0, c.z), Vector3(dx1 - dx0, door[2] - y0, sz.z))   # sill
			_kbox(body, xf, Vector3((dx0 + dx1) / 2.0, (door[3] + y1) / 2.0, c.z), Vector3(dx1 - dx0, y1 - door[3], sz.z))   # lintel
		else:
			_kbox(body, xf, c, sz)

func _kbox(body: StaticBody3D, xf: Transform3D, c: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz; cs.shape = bx
	cs.transform = xf * Transform3D(Basis.IDENTITY, c); body.add_child(cs)

# walkable slope along z from (za, ya) to (zb, yb), 5.1 m wide at x = xt, top surface on the line
func _slope_floor(body: StaticBody3D, za: float, ya: float, zb: float, yb: float) -> void:
	var dz: float = zb - za; var dy: float = yb - ya
	var ang: float = atan2(dy, dz)   # rotation about X: positive tilts +Z downward, so use -ang for a rise toward +Z
	var length: float = sqrt(dz * dz + dy * dy)
	var up := Vector3(0, cos(ang), -sin(ang))
	_box(body, Vector3(xt, (ya + yb) / 2.0, (za + zb) / 2.0) - up * 0.15, Vector3(5.1, 0.3, length), -ang)

# S-jog (two R50 arcs, 34.9 deg each, x 18 -> 0): Marwan 3 shells R/L, Hotaru track arcs + 2.51 m straight, y -5.55 for all. Concave colliders from the shells, chord floor boxes.
func _process(dt: float) -> void:
	if _x_closed: _xing_tick(dt)
	if ug == null and not hide_above: return
	_acc += dt
	if _acc < 0.25: return
	_acc = 0.0
	if _pl == null: _pl = get_parent().get("player")
	if _pl != null:
		if ug != null: ug.visible = _pl.global_position.y < -1.2
		else: visible = _pl.global_position.y < -1.2

func build_jog() -> void:
	hide_above = true; visible = false
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_south.json")).jog
	xt = 18.0; rail_y = -5.55
	var body := StaticBody3D.new(); body.name = "RailJogBody"; add_child(body)
	var sz: Array = j.straight_z; var sl: float = sz[1] - sz[0]
	_piece("metro_tunnel_5_75", Vector3(18.0, rail_y, (sz[0] + sz[1]) / 2.0), 0.0, 40.0, Vector3(1, 1, sl / 5.75))
	_level_colliders(body, sz[0], sz[1])
	var t: Dictionary = j.track
	_piece("rail_track_straight_2p514", Vector3(t.straight[0], rail_y, t.straight[1]), 270.0, 40.0)
	_piece("rail_track_arc_r50_34p9_R", Vector3(t.arc_r[0], rail_y, t.arc_r[1]), 270.0, 60.0)
	_piece("rail_track_arc_r50_34p9_L", Vector3(t.arc_l[0], rail_y, t.arc_l[1]), t.arc_l_yaw, 60.0)
	var n0 := get_child_count()
	_piece("rail_tunnel_sjog_R50_R", Vector3(j.r_entry[0], rail_y, j.r_entry[1]), 0.0, 60.0)
	_piece("rail_tunnel_sjog_R50_L", Vector3(j.l_entry[0], rail_y, j.l_entry[1]), j.l_yaw, 60.0)
	for k in 2:
		var sh := get_child(n0 + k) as Node3D
		for mi in sh.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			var cs := CollisionShape3D.new(); cs.shape = m.mesh.create_trimesh_shape()
			cs.transform = sh.transform * m.transform; body.add_child(cs)
	for arc in [[j.r_entry, 0.0, -1.0], [j.l_entry, deg_to_rad(j.l_yaw), 1.0]]:
		_arc_boxes(body, Vector2(arc[0][0], arc[0][1]), arc[1], arc[2], j.R, j.th, 10, 7.5, rail_y - 0.3, 0.6)   # floor
		_arc_boxes(body, Vector2(arc[0][0], arc[0][1]), arc[1], arc[2], j.R, j.th, 10, 9.0, rail_y + 5.3, 0.5)   # roof, top at street level (the ground slab is cut above the tunnel)
	_box(body, Vector3(18.0, rail_y + 5.3, (sz[0] + sz[1]) / 2.0), Vector3(9.0, 0.5, sl))
	# visible roof: the sjog shells leave a strip of sky open along the curves, so a dark ceiling slab (the same chords as the roof collider) closes it. One MultiMesh, one draw.
	var xf: Array = [Transform3D(Basis.from_scale(Vector3(9.0, 0.5, sl)), Vector3(18.0, rail_y + 5.3, (sz[0] + sz[1]) / 2.0))]
	for arc in [[j.r_entry, 0.0, -1.0], [j.l_entry, deg_to_rad(j.l_yaw), 1.0]]:
		xf.append_array(_arc_roof_xf(Vector2(arc[0][0], arc[0][1]), arc[1], arc[2], j.R, j.th, 10, 9.0, rail_y + 5.3, 0.5))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new(); bm.size = Vector3.ONE; mm.mesh = bm; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.30, 0.31, 0.35); rmat.cull_mode = BaseMaterial3D.CULL_DISABLED; bm.material = rmat
	var rmi := MultiMeshInstance3D.new(); rmi.multimesh = mm; rmi.name = "JogRoof"; rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rmi.custom_aabb = AABB(Vector3(-10, -3, -60), Vector3(40, 6, 80)); add_child(rmi)

func _arc_roof_xf(e: Vector2, a0: float, sgn: float, rr: float, th: float, n: int, width: float, y: float, h: float) -> Array:
	var out := []
	var dirv := Vector2(sin(a0), cos(a0)); var perp := Vector2(cos(a0), -sin(a0)) * sgn
	for i in n:
		var f0: float = th * i / n; var f1: float = th * (i + 1) / n; var fm: float = (f0 + f1) / 2.0
		var pm := e + rr * (dirv * sin(fm) + perp * (1.0 - cos(fm)))
		var ln: float = 2.0 * rr * sin((f1 - f0) / 2.0) + 0.4
		out.append(Transform3D(Basis(Vector3.UP, a0 + (fm if sgn > 0.0 else -fm)) * Basis.from_scale(Vector3(width, h, ln)), Vector3(pm.x, y, pm.y)))
	return out

# chord boxes along an arc: entry point e (x, z), entry heading angle a0 (dir = (sin a, cos a)), sgn +1 turns toward +X side, -1 toward -X; box centre y, thickness h
func _arc_boxes(body: StaticBody3D, e: Vector2, a0: float, sgn: float, rr: float, th: float, n: int, width: float, y: float, h: float) -> void:
	var dirv := Vector2(sin(a0), cos(a0)); var perp := Vector2(cos(a0), -sin(a0)) * sgn
	for i in n:
		var f0: float = th * i / n; var f1: float = th * (i + 1) / n; var fm: float = (f0 + f1) / 2.0
		var pm := e + rr * (dirv * sin(fm) + perp * (1.0 - cos(fm)))
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(width, h, 2.0 * rr * sin((f1 - f0) / 2.0) + 0.4); cs.shape = bx
		cs.position = Vector3(pm.x, y, pm.y); cs.rotation.y = a0 + (fm if sgn > 0.0 else -fm); body.add_child(cs)

# East leg (Hotaru v3 rows shifted -0.7 in x and z to start at the curve exit (14.0, 152.9), +0.25 in y for UG): 9 tunnel modules x 14..194, east portal + ramp up to grade at x 219, S3 surface platform + building, at-grade track.
func build_east() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_south.json")).east
	rail_y = -5.55; hide_above = true
	var zc: float = j.z
	var body := StaticBody3D.new(); body.name = "RailEastBody"; add_child(body)
	ug = Node3D.new(); ug.name = "UG"; ug.visible = false; add_child(ug)
	_pp = ug
	var x0: float = j.x0
	for k in int(j.modules):
		var xm: float = x0 + 10.0 + 20.0 * k
		_piece("rail_tunnel_20_v2", Vector3(xm, rail_y, zc), 0.0, 60.0)
	_pp = null
	var x1: float = x0 + 20.0 * int(j.modules)
	# tunnel colliders along X: floor, two walls (clear width 6.0), roof
	var len: float = x1 - x0; var xm2: float = (x0 + x1) / 2.0
	_box(body, Vector3(xm2, rail_y - 0.3, zc), Vector3(len, 0.6, 7.5))
	_box(body, Vector3(xm2, rail_y + 2.6, zc - 3.375), Vector3(len, 5.2, 0.75))
	_box(body, Vector3(xm2, rail_y + 2.6, zc + 3.375), Vector3(len, 5.2, 0.75))
	_box(body, Vector3(xm2, rail_y + 4.95, zc), Vector3(len, 0.5, 7.5))
	_piece("rail_portal_face", Vector3(x1, rail_y, zc), 180.0, 70.0)
	_kit_boxes(body, "rail_portal_face", Vector3(x1, rail_y, zc), 180.0)
	var rx: float = j.ramp_top_x
	_piece("rail_ramp_25", Vector3(rx, rail_y + 5.0, zc), 180.0, 70.0)
	_kit_boxes(body, "rail_ramp_25", Vector3(rx, rail_y + 5.0, zc), 180.0, true)
	# walkable slope along +X from the portal (y rail) up to grade
	var xa: float = x1 + 0.25
	var ang: float = atan2(-0.05 - rail_y, rx - xa)
	var length: float = sqrt((rx - xa) * (rx - xa) + (rail_y + 0.05) * (rail_y + 0.05))
	var up := Vector3(-sin(ang), cos(ang), 0)
	_box(body, Vector3((xa + rx) / 2.0, (rail_y - 0.05) / 2.0, zc) - up * 0.15, Vector3(length, 0.3, 5.1)).rotation.z = ang
	var s3: Dictionary = j.s3
	_piece("rail_station_surf_platform_36", Vector3(s3.x, 0.0, s3.pz), 0.0, 90.0)
	_kit_boxes(body, "rail_station_surf_platform_36", Vector3(s3.x, 0.0, s3.pz), 0.0)
	_piece("rail_station_surf_building", Vector3(s3.x, 0.0, s3.bz), 180.0, 90.0)
	_kit_boxes(body, "rail_station_surf_building", Vector3(s3.x, 0.0, s3.bz), 180.0)
	for xg in j.grade_x: _piece("rail_track_20_v2" if xg > 290.0 else "rail_track_20", Vector3(xg, 0.0, zc), 0.0, 90.0)

# Av5 pedestrian underpass (Hotaru v3 F6, position approved by Marwan via Main): 3 tunnel modules x 8 m centred x 0 along X under the rail line, centreline z 109.0, stairs at x -12 (west, yaw 180) and +12 (east).
# Floor -2.75 (spec -2.70, dropped 5 cm so the roof is not coplanar with the track ballast): roof top and stair top land at -0.05, the far-field ground top.
func build_underpass() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_south.json")).underpass
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_colliders/ped_ug_v2.json"))
	var body := StaticBody3D.new(); body.name = "PedUgBody"; add_child(body)
	var fy: float = j.floor_y; var zc: float = j.z
	var parts := []
	for xm in [-8.0, 0.0, 8.0]: parts.append(["ped_ug_tunnel_v2", "ped_ug_tunnel", xm, 0.0])
	parts.append(["ped_ug_stair_v2", "ped_ug_stair", 12.0, 0.0]); parts.append(["ped_ug_stair_v2", "ped_ug_stair", -12.0, 180.0])
	for p in parts:
		var pos := Vector3(p[2], fy, zc)
		_piece(p[0], pos, p[3], 45.0)
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(p[3])), pos)
		for b in doc[p[1]].boxes:
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(b.size[0], b.size[1], b.size[2]); cs.shape = bx
			var lb := Basis.IDENTITY
			if b.has("rot_deg"): lb = Basis.from_euler(Vector3(deg_to_rad(b.rot_deg[0]), deg_to_rad(b.rot_deg[1]), deg_to_rad(b.rot_deg[2])))
			cs.transform = xf * Transform3D(lb, Vector3(b.center[0], b.center[1], b.center[2])); body.add_child(cs)
	_cover_underpass_slivers()

# Av5 underpass stairs: 0.15 to 0.3 m of the stair opening beside the stair walls showed the sky (no mesh and no floor there). Flat pavement-coloured strips close it at grade, over the wall tops.
func _cover_underpass_slivers() -> void:
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.46, 0.49, 0.58); mat.roughness = 1.0
	for xr in [Vector2(-18.8, -11.9), Vector2(11.9, 18.8)]:
		for zr in [Vector2(107.75, 108.05), Vector2(109.95, 110.25)]:
			var mi := MeshInstance3D.new(); mi.name = "UgSliverCover"; var bm := BoxMesh.new(); bm.size = Vector3(xr.y - xr.x, 0.04, zr.y - zr.x); mi.mesh = bm
			mi.material_override = mat; mi.position = Vector3((xr.x + xr.y) * 0.5, -0.07, (zr.x + zr.y) * 0.5); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

# ---- Av5 level crossing (Hotaru crossing set, preview): two full-width gates, two signals, two fumikiri signs. No train exists yet, so the gates stand OPEN (arms +75 deg, arm colliders off)
# and the lamps are dark; set_crossing_closed(true) closes both arms (colliders on) and flashes the lamps alternately.
const XING := [["crossing_gate_6m2", -3.5, 0.5, 93.3, 270.0], ["crossing_gate_6m2", 3.5, 0.5, 106.7, 90.0],
	["crossing_signal", -3.9, 0.35, 92.6, 180.0], ["crossing_signal", 3.9, 0.35, 92.6, 0.0], ["crossing_signal", 3.9, 0.35, 107.4, 0.0], ["crossing_signal", -3.9, 0.35, 107.4, 180.0],   # south side pair (point mirror of the north pair)
	["crossing_sign_fumikiri", -17.5, 0.35, 92.6, 180.0], ["crossing_sign_fumikiri", 17.5, 0.35, 92.6, 0.0]]
var _x_arms: Array = []    # [Node3D arm, closed rotation z]
var _x_arm_cols: Array = []
var _x_lamps: Array = []   # [lamp_L material, lamp_R material] per signal
var _x_closed := false
var _x_t := 0.0

func build_crossing() -> void:
	var body := StaticBody3D.new(); body.name = "CrossingBody"; add_child(body)
	for row in XING:
		var nm: String = row[0]; var pos := Vector3(row[1], row[2], row[3]); var yaw: float = row[4]
		_piece(nm, pos, yaw, 55.0)
		var node: Node3D = get_child(get_child_count() - 1) as Node3D
		if _pp != null: node = _pp.get_child(_pp.get_child_count() - 1) as Node3D
		var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_colliders/" + nm + "_colliders.json"))
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
		for b in doc.walls if doc.has("walls") else []:
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(b.size[0], b.size[1], b.size[2]); cs.shape = bx
			cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(b.centre[0], b.centre[1], b.centre[2])); body.add_child(cs)
			if nm == "crossing_gate_6m2" and String(b.note).begins_with("arm"): _x_arm_cols.append(cs)
		if nm == "crossing_gate_6m2":
			for an in ["arm", "arm_b"]:
				var a := node.find_child(an, true, false) as Node3D
				if a != null: _x_arms.append(a)
		elif nm == "crossing_signal":
			var pair := []
			for ln in ["lamp_L", "lamp_R"]:
				var l := node.find_child(ln, true, false) as MeshInstance3D
				if l != null and l.mesh != null and l.mesh.surface_get_material(0) is StandardMaterial3D:
					var m := (l.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
					l.material_override = m; m.emission_enabled = true; pair.append(m)
			_x_lamps.append(pair)
	set_crossing_closed(false)

func set_crossing_closed(on: bool) -> void:
	_x_closed = on
	for a in _x_arms: (a as Node3D).rotation.z = 0.0 if on else deg_to_rad(75.0)
	for c in _x_arm_cols: (c as CollisionShape3D).disabled = not on
	if not on: for pair in _x_lamps: for m in pair: (m as StandardMaterial3D).emission_energy_multiplier = 0.0
	set_process(on)

func _xing_tick(dt: float) -> void:
	if not _x_closed: return
	_x_t += dt
	var phase := int(_x_t * 2.0) % 2   # 1 Hz alternate flash
	for pair in _x_lamps:
		for i in pair.size(): (pair[i] as StandardMaterial3D).emission_energy_multiplier = 5.0 if i == phase else 0.0
