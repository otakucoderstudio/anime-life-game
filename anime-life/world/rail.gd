extends Node3D
# Rail B2 underground, PR 1: north portal, ramp, cover tunnel, S1 platform hall. Data: data/rail_b2.json.
# Pieces are Hotaru's metro kit v1.1 and station set v2 (see assets/models/rail/CREDITS.txt). Track at x = data.x, running along Z.
const DIR := "res://assets/models/rail/"
var xt := 18.0
var rail_y := -5.0
var stats := {"nodes": 0, "tris": 0}
var track_pts: Array = []

# slab rectangles [x0, x1, z0, z1] minus the rail corridor holes of data/rail_b2.json
static func slab_rects(base: Array) -> Array:
	var rj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_b2.json"))
	var rects := [base]
	for h in rj.holes:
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
	_piece("metro_tunnel_portal_ramp", Vector3(xt, 0, pz), 0.0, 120.0)
	_piece("metro_ramp_25", Vector3(xt, 0, rt), 0.0, 100.0)
	track_pts.append([pz, rt, "portal"]); track_pts.append([rt, rb, "ramp"])
	_ramp_colliders(body, rt, rb)
	var zc: float = j.tunnel_modules_z[0]
	for z in j.tunnel_modules_z:
		_piece("metro_tunnel_20", Vector3(xt, rail_y, z), 0.0, 100.0)
		_level_colliders(body, z - 10.0, z + 10.0)
		track_pts.append([z - 10.0, z + 10.0, "tunnel"])
	var s1: float = j.s1_center_z; var hh: float = j.s1_half
	# platform hall: file X is the long axis; yaw -90 turns it along +Z; its track sits at file z=-1.8 so shift x by +1.8
	_piece("rail_station_ug_platform_36", Vector3(xt - 1.8, rail_y, s1), -90.0, 140.0)
	_hall_colliders(body, s1, hh)
	track_pts.append([s1 - hh, s1 + hh, "station"])
	# plug the open south end of the hall until the next rail PR continues the tunnel
	_box(body, Vector3(xt, rail_y + 2.5, s1 + hh + 0.25), Vector3(8, 6, 0.5))

func _piece(nm: String, pos: Vector3, yaw: float, vis: float) -> void:
	var ps = load(DIR + nm + ".glb")
	if ps == null: push_error("rail: missing " + nm); return
	var n: Node3D = ps.instantiate(); n.position = pos; n.rotation_degrees.y = yaw; n.name = nm
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = vis; gi.visibility_range_end_margin = 5.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null: stats.tris += 1
	add_child(n); stats.nodes += 1

func _box(body: StaticBody3D, c: Vector3, sz: Vector3, rot_x := 0.0) -> void:
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = sz; cs.shape = b
	cs.position = c; cs.rotation.x = rot_x; body.add_child(cs)

# level run between z0 and z1: floor, two side walls at clear width 6.0, roof at ground level
func _level_colliders(body: StaticBody3D, z0: float, z1: float) -> void:
	var len: float = z1 - z0; var zm: float = (z0 + z1) / 2.0
	_box(body, Vector3(xt, rail_y - 0.3, zm), Vector3(7.5, 0.6, len))
	_box(body, Vector3(xt - 3.375, rail_y + 2.6, zm), Vector3(0.75, 5.2, len))
	_box(body, Vector3(xt + 3.375, rail_y + 2.6, zm), Vector3(0.75, 5.2, len))
	_box(body, Vector3(xt, rail_y + 4.95, zm), Vector3(7.5, 0.5, len))

# platform hall (file X long axis -> world Z, file z -> world x mirrored): floor, platform block, side walls, roof, end walls with the 6.0 x 4.6 bore on the north end
func _hall_colliders(body: StaticBody3D, zc: float, half: float) -> void:
	var x0 := xt - 1.8 - 5.5; var x1 := xt - 1.8 + 5.5; var len: float = half * 2.0
	_box(body, Vector3((x0 + x1) / 2.0, rail_y - 0.3, zc), Vector3(x1 - x0, 0.6, len))
	var px0 := xt - 1.8 - 5.0; var px1 := xt - 1.8 + 0.065
	_box(body, Vector3((px0 + px1) / 2.0, rail_y + 0.775, zc), Vector3(px1 - px0, 1.55, len - 0.5))
	_box(body, Vector3(x0 + 0.25, rail_y + 2.75, zc), Vector3(0.5, 5.5, len))
	_box(body, Vector3(x1 - 0.25, rail_y + 2.75, zc), Vector3(0.5, 5.5, len))
	_box(body, Vector3((x0 + x1) / 2.0, rail_y + 5.25, zc), Vector3(x1 - x0, 0.5, len))
	var zn: float = zc - half + 0.125
	_box(body, Vector3((x0 + xt - 3.0) / 2.0, rail_y + 2.75, zn), Vector3(xt - 3.0 - x0, 5.5, 0.25))
	_box(body, Vector3((xt + 3.0 + x1) / 2.0, rail_y + 2.75, zn), Vector3(x1 - xt - 3.0, 5.5, 0.25))
	_box(body, Vector3(xt, rail_y + 5.05, zn), Vector3(6.0, 0.9, 0.25))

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
