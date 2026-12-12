# H1 WINDOW + LIGHT SWITCH PROTOTYPE. Room-local, built from our own geometry, added as a child of the H1 interior.
#
# WHY A PARTITION AND NOT A HOLE IN HER WALL. Hotaru's interior GLB is her asset and the record's mesh binding is checked
# against it, so cutting a window into it here would put a hole in the thing every walk and every gate measures. The
# prototype is therefore a real wall of ours - four boxes around a genuine opening - standing in her room, and the leaf,
# the light and the switch are wired to it. When she delivers a window leaf and a wall that carries an opening, the same
# node moves onto her wall and nothing else in this file changes.
#
# THE LEAF REUSES THE DOOR LEAF'S INTERACTION PATH, deliberately: proximity to the hinge, a target of 0 or 1, move_toward
# at a fixed rate, and a transform that is a pure function of openness (see interior.gd's _leaf_tick/_leaf_set). The pivot
# is the leaf's own inner face at the opening's hinge edge, the same convention her door record uses.
#
# THE SWITCH IS A LATCH, not a level: the room light toggles once when the player comes within reach and does not toggle
# again until they leave the radius. Without the latch the light would strobe while the player stands at the switch.
extends Node3D

const WALL_Z := 1.60          # partition centre, room-local z
const WALL_T := 0.12          # thickness
const WALL_X := 1.30          # half width
const SILL_Y := 1.05          # opening bottom (1.00 m above the 0.26 floor)
const HEAD_Y := 2.05          # opening top
const OPEN_X := 0.45          # opening half width
const SWING_DEG := 80.0       # inward, toward -z
const NEAR_M := 2.00          # distance from the hinge at which the sash starts to open
const SWITCH_M := 1.20        # reach of the switch
const LIGHT_OFF := 0.10       # room light gain with the switch off

var room = null               # the interior this belongs to (set by bind)
var sash: Node3D = null
var sash_rest := Transform3D()
var sash_open := 0.0
var window_spot: SpotLight3D = null
var window_glow: OmniLight3D = null
var lever: Node3D = null
var light_on := true
var _armed := true
var last_d := -1.0

func bind(room_node) -> void:
	room = room_node
	_build()
	set_process(true)

func _mat(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m

func _box(centre: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat
	body.add_child(mi)
	body.position = centre
	add_child(body)
	return body

func _visual_box(centre: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat
	mi.position = centre
	add_child(mi)
	return mi

func _build() -> void:
	var plaster := _mat(Color(0.86, 0.83, 0.78), 0.95)
	var timber := _mat(Color(0.42, 0.30, 0.20), 0.7)
	var brass := _mat(Color(0.72, 0.60, 0.32), 0.35, 0.8)
	# ---- the wall, as four boxes around the opening ----
	var y0 := 0.26
	var y1 := 2.46
	var hz := WALL_T * 0.5
	_box(Vector3((-WALL_X + -OPEN_X) * 0.5, (y0 + y1) * 0.5, WALL_Z), Vector3(WALL_X - OPEN_X, y1 - y0, WALL_T), plaster)
	_box(Vector3((WALL_X + OPEN_X) * 0.5, (y0 + y1) * 0.5, WALL_Z), Vector3(WALL_X - OPEN_X, y1 - y0, WALL_T), plaster)
	_box(Vector3(0.0, (y0 + SILL_Y) * 0.5, WALL_Z), Vector3(OPEN_X * 2.0, SILL_Y - y0, WALL_T), plaster)
	_box(Vector3(0.0, (HEAD_Y + y1) * 0.5, WALL_Z), Vector3(OPEN_X * 2.0, y1 - HEAD_Y, WALL_T), plaster)
	# the reveal: a timber lining inside the opening, so the wall reads as a wall with a hole rather than a gap
	var t := 0.03
	_visual_box(Vector3(0.0, SILL_Y + t * 0.5, WALL_Z + hz + t * 0.5), Vector3(OPEN_X * 2.0, t, 0.10), timber)
	_visual_box(Vector3(0.0, HEAD_Y - t * 0.5, WALL_Z), Vector3(OPEN_X * 2.0, t, WALL_T + 0.02), timber)
	_visual_box(Vector3(-OPEN_X + t * 0.5, (SILL_Y + HEAD_Y) * 0.5, WALL_Z), Vector3(t, HEAD_Y - SILL_Y, WALL_T + 0.02), timber)
	_visual_box(Vector3(OPEN_X - t * 0.5, (SILL_Y + HEAD_Y) * 0.5, WALL_Z), Vector3(t, HEAD_Y - SILL_Y, WALL_T + 0.02), timber)
	# ---- the sash, hinged on the opening's -x edge, pivot on the leaf's own inner face ----
	sash = Node3D.new()
	sash.position = Vector3(-OPEN_X, SILL_Y, WALL_Z - hz)
	add_child(sash)
	sash_rest = sash.transform
	var w := OPEN_X * 2.0
	var h := HEAD_Y - SILL_Y
	var bar := 0.055
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.72, 0.82, 0.88, 0.30)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.1; glass.roughness = 0.08
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var s_mi := MeshInstance3D.new(); var s_bm := BoxMesh.new(); s_bm.size = Vector3(w - bar * 2.0, h - bar * 2.0, 0.012)
	s_mi.mesh = s_bm; s_mi.material_override = glass; s_mi.position = Vector3(w * 0.5, h * 0.5, 0.0); sash.add_child(s_mi)
	for r in [[Vector3(w * 0.5, bar * 0.5, 0.0), Vector3(w, bar, 0.03)],
			[Vector3(w * 0.5, h - bar * 0.5, 0.0), Vector3(w, bar, 0.03)],
			[Vector3(bar * 0.5, h * 0.5, 0.0), Vector3(bar, h, 0.03)],
			[Vector3(w - bar * 0.5, h * 0.5, 0.0), Vector3(bar, h, 0.03)],
			[Vector3(w * 0.5, h * 0.5, 0.0), Vector3(bar * 0.6, h, 0.02)]]:
		var f := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = r[1]
		f.mesh = fb; f.material_override = timber; f.position = r[0]; sash.add_child(f)
	var handle := MeshInstance3D.new(); var hb := BoxMesh.new(); hb.size = Vector3(0.03, 0.14, 0.03)
	handle.mesh = hb; handle.material_override = brass; handle.position = Vector3(w - bar * 1.4, h * 0.5, 0.03); sash.add_child(handle)
	# ---- the daylight that the sash gates ----
	window_spot = SpotLight3D.new()
	window_spot.position = Vector3(0.0, (SILL_Y + HEAD_Y) * 0.5 + 0.25, WALL_Z + 0.55)
	window_spot.rotation_degrees = Vector3(-72.0, 180.0, 0.0)
	window_spot.spot_range = 6.0; window_spot.spot_angle = 52.0
	window_spot.light_color = Color(1.0, 0.96, 0.88); window_spot.light_energy = 2.2
	# THE DIM IS OCCLUSION, NOT A MULTIPLIER. The daylight casts shadows and the sash's own meshes cast them, so the room
	# goes dark because the leaf is physically between the light and the room. A rotation-driven energy scalar cannot say
	# that, and design rejected it: with one light glazed and one openable, the open-versus-closed difference is exactly
	# what the leaf blocks, which is a shadow, not a number.
	window_spot.shadow_enabled = true
	window_spot.shadow_bias = 0.03
	window_spot.shadow_normal_bias = 1.0
	add_child(window_spot)
	window_glow = OmniLight3D.new()
	window_glow.position = Vector3(0.0, SILL_Y + 0.9, WALL_Z - 0.7)
	window_glow.omni_range = 3.4; window_glow.light_color = Color(1.0, 0.95, 0.86); window_glow.light_energy = 0.55
	add_child(window_glow)
	# ---- the switch, on the room side of the wall beside the window ----
	var plate := _visual_box(Vector3(1.05, 1.35, WALL_Z - hz - 0.012), Vector3(0.10, 0.16, 0.024), plaster)
	lever = Node3D.new(); lever.position = Vector3(1.05, 1.35, WALL_Z - hz - 0.03); add_child(lever)
	var lv := MeshInstance3D.new(); var lb := BoxMesh.new(); lb.size = Vector3(0.045, 0.06, 0.03)
	lv.mesh = lb; lv.material_override = brass; lever.add_child(lv)
	_apply()

func _process(dt: float) -> void:
	var m = get_parent().get_parent() if get_parent() != null else null
	var p = m.player if (m != null and "player" in m) else null
	if p == null: return
	# the sash: same rule as the door leaf - near the hinge opens it, walking away closes it
	var hinge_world: Vector3 = to_global(Vector3(-OPEN_X, SILL_Y, WALL_Z - WALL_T * 0.5))
	var d: float = (p as Node3D).global_position.distance_to(hinge_world)
	last_d = d
	sash_open = move_toward(sash_open, 1.0 if d < NEAR_M else 0.0, dt * 2.5)
	# the sash's own origin IS the hinge point, so a rotation about its local Y is the whole motion - same shape as the
	# door leaf's _leaf_set, whose hinge is likewise its node origin
	sash.rotation = Vector3(0.0, deg_to_rad(SWING_DEG) * sash_open, 0.0)
	# the switch: latched, toggles once per approach
	var sw_world: Vector3 = to_global(Vector3(1.05, 1.35, WALL_Z - WALL_T * 0.5))
	# HORIZONTAL distance to the switch: a person standing under a wall switch reaches it, so the 1.09 m from the plate to
	# the player's origin (its feet) must not count against the reach. The 3D distance made a switch 1.36 m away read as
	# out of reach at 1.20 m, which is how tonight's first capture failed.
	var ds: float = Vector2((p as Node3D).global_position.x - sw_world.x, (p as Node3D).global_position.z - sw_world.z).length()
	if ds < SWITCH_M and _armed:
		_armed = false
		light_on = not light_on
		_apply()
	elif ds > SWITCH_M * 1.6:
		_armed = true
	_apply()

func _apply() -> void:
	# the sash gates the daylight: fully open passes it, closed leaves a sliver (a room is never truly dark)
	# the daylight keeps a CONSTANT energy: the difference between open and shut is the leaf's shadow, not a scale factor
	if window_spot != null: window_spot.light_energy = 2.2
	if window_glow != null: window_glow.light_energy = 0.55
	# the switch drives the room's own lamps through the interior's existing gain, not a second lighting path
	if room != null and "light_gain" in room:
		room.light_gain = 1.0 if light_on else LIGHT_OFF
	if lever != null: lever.rotation_degrees = Vector3(0.0, 0.0, 18.0 if light_on else -18.0)

func state() -> String:
	return "sash_open=%.3f light_on=%s d=%.3f player=(%.2f,%.2f,%.2f) hinge=(%.2f,%.2f,%.2f)" % [sash_open, str(light_on), last_d, (get_parent().get_parent().player as Node3D).global_position.x, (get_parent().get_parent().player as Node3D).global_position.y, (get_parent().get_parent().player as Node3D).global_position.z, to_global(Vector3(-OPEN_X, SILL_Y, WALL_Z - WALL_T * 0.5)).x, to_global(Vector3(-OPEN_X, SILL_Y, WALL_Z - WALL_T * 0.5)).y, to_global(Vector3(-OPEN_X, SILL_Y, WALL_Z - WALL_T * 0.5)).z]
