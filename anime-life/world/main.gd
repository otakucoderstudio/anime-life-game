extends Node3D
# Entry point. Builds the district from data/map_v4.json, then the player, touch UI and door/interior logic.
const Builder := preload("res://world/district.gd")
const PlayerScript := preload("res://player/player.gd")
var mapfly: CanvasLayer
var driving: CanvasLayer
var train_cab: CanvasLayer
var player: CharacterBody3D
var district: Node3D
var far_field: Node3D
var zones: Node3D = null   # the outer zones' ground, beach and sea: built at world scale, so a room standing at 300+x does not get out of its way on its own
var mall: Node3D
var streaming: Node = null   # district streaming manager (world/streaming.gd)
var daynight: Node
var crossing: Node = null
var train: Node3D
var train_north: Node3D
var night_lights: Node3D
var env: Environment
var sun: DirectionalLight3D
var interior: Node3D
var inside_kind := ""
var return_pos := Vector3.ZERO
var interior_specs := {}
var doors: Array = []
var closed_doors := 0
# DOORS CLOSED UNTIL THEY HAVE A LEAF OF THEIR OWN AND A ROOM INSIDE THE BUILDING. These fourteen fronts are enterable in the
# data but carry no leaf mechanism at all, so crossing the line fades the player into a room built 300 m away through a
# painted doorway. Same rule as the outer-ring shell fronts (#548): the front stays exactly as it looks, the trigger goes,
# and each door comes back by deleting its row here the day it has both. Positions are the door points, to 0.05 m.
const CLOSED_DOORS := [
	Vector2(9.72, -65.25),      # home
	Vector2(-9.72, -86.10),     # library
	Vector2(-9.72, -130.70),    # supermarket
	Vector2(-9.72, -68.45),     # boutique
	Vector2(10.15, -80.00),     # metro
	Vector2(-9.72, -58.00),     # apartment_a
	Vector2(-30.71, -56.00),    # apartment_b
	Vector2(-29.31, -68.00),    # house_a
	Vector2(-30.11, -80.00),    # house_b
	Vector2(36.20, -110.40),    # school
	Vector2(12.80, 184.50),     # barber
	Vector2(-82.80, 190.10),    # electronics
	Vector2(82.80, 185.20),     # clothing
	Vector2(57.20, 190.10),     # bookstore
]
func door_closed(x: float, z: float) -> bool:
	for c in CLOSED_DOORS:
		if absf(c.x - x) < 0.05 and absf(c.y - z) < 0.05: return true
	return false

var _fading := false        # a door fade is running: no second entry, no prompts acted on
var _door_tex: ImageTexture = null   # the street seen from the door, photographed on the way in and put in the doorway
var mission: Node3D                  # the one mission (world/mission.gd): keepers, the countdown, the two ways to fail
var fade_rect: ColorRect
var kind_idx := {}
var colliders := {}
var street_lights_on := true
# Fog reach in metres. Begin is where the fade starts (just past the buildings across the street) and End is where
# the far field is fully sky. Tuned by eye on the long view down the street, which is the shot that shows it.
# FOG, RETUNED TO A STREET. 28 m to 150 m put the whole fade inside the block the player is standing in, so a facade
# 40 m away was already a fifth of the way to the sky and the far end of the street stopped rather than receded. A
# street reads deepest when the near third is untouched and the fade happens across the buildings the player is
# walking toward: 45 m to 340 m keeps the pavement he is on clear and lets the far block sit back in the air.
const FOG_BEGIN := 45.0
const FOG_END := 340.0
var _shadow_core := 40.0     # the quality tier's shadow distance, used outside the east zone
var _shadow_now := -1.0
var traffic: Node3D
var bus: Node3D
var car: Node3D
const InteriorScript := preload("res://world/interior.gd")
# Shadow reach follows the player's zone. The east zone (the mall lot and the far towers) needs a longer reach to
# cast anything; measured at the mall viewpoint, 120 m costs +2 draw calls and +8% primitives there, while raising
# it for the whole map costs +26 draw calls and +29% primitives downtown. Set SHADOW_EAST_DIST to 0 to switch off.
const SHADOW_EAST_X := 100.0
const SHADOW_EAST_DIST := 60.0
# The second consist runs the S1 service down in the dip tunnel and is out of sight from most of the map, but GL
# Compatibility has no occlusion culling, so it was still drawing 22 calls from the south alleys 144 m away. Hide it
# past this distance, measured to the nearest point of the set. 0 = off.
const SECOND_CONSIST_CULL_M := 140.0
# Ultra look: more shadow distance and cascades, glow, filmic tonemap and a light colour grade. Lower tiers keep the original flat look.
func _apply_look() -> void:
	var c: Dictionary = Quality.cfg()
	_shadow_core = float(c.get("shadow_dist", 26.0))
	sun.directional_shadow_max_distance = _shadow_core
	_shadow_now = -1.0
	# One tight box around the player on every tier a phone can reach; Ultra keeps its four splits because it has the
	# atlas and the draw budget for a long reach, and nothing below it can afford four passes over the street.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(c.get("splits", 1)) >= 4 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 1.6 if int(c.get("soft", 2)) >= 4 else 1.0
	env.glow_enabled = bool(c.get("glow", false)); env.glow_intensity = 0.4; env.glow_strength = 0.8; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.3; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if bool(c.get("filmic", false)) else Environment.TONE_MAPPER_LINEAR
	# Forward Mobile (Vulkan) only: SSAO, real HDR glow and a filmic tonemap on the top tier. GL Compatibility (the default) skips all of this: no SSAO there and its glow whitens the sky.
	var mob: bool = RenderingServer.get_rendering_device() != null
	var top: bool = bool(c.get("grade", false)) and mob
	env.ssao_enabled = top; env.ssao_radius = 1.6; env.ssao_intensity = 2.2; env.ssao_power = 1.6
	env.glow_enabled = top; env.glow_intensity = 0.6; env.glow_strength = 0.9; env.glow_bloom = 0.06; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	if top: env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 6.0
	env.adjustment_enabled = bool(c.get("grade", false)); env.adjustment_saturation = 1.12; env.adjustment_contrast = 1.06; env.adjustment_brightness = 1.0
func _ready():
	var wenv := WorldEnvironment.new()
	var e := Environment.new()
	env = e
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.84, 0.95)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.95)
	e.ambient_light_energy = 0.45
	# Aerial perspective. Exponential fog at density 0.0014 does nothing until 300 m, which is why the far buildings
	# arrived at exactly the contrast of the near ones and the street ended at a line. Depth fog with a near start
	# fades distance into the horizon colour instead: at 60 m a facade is 15% sky, at 150 m it is most of the way
	# there. fog_sky_affect is 0 so the sky itself is not fogged (that is what turns a fogged sky grey), and the
	# colour is written every frame from the sky's own horizon band in daynight.gd.
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color(0.78, 0.86, 0.95)
	e.fog_light_energy = 1.0
	e.fog_depth_begin = FOG_BEGIN
	e.fog_depth_end = FOG_END
	e.fog_depth_curve = 1.0
	e.fog_sky_affect = 0.0
	e.fog_aerial_perspective = 0.0
	wenv.environment = e
	add_child(wenv)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 0.6
	sun.shadow_enabled = Quality.cfg().shadows
	# One orthogonal map, sized to the player, not a cascade. The bias that used to be needed (16 / 20, for the train's
	# lining) was measured against a 40 m box spread over two splits; a single 26 m box puts the same atlas over a
	# quarter of the area, so the depth precision is there and the bias can come back down to where the shadow starts
	# at the sole of the shoe instead of a hand's width away. 0.05 / 0.4 at 2048 over 52 m is 2.5 cm per texel and the
	# contact is clean on the road; 0.12 / 1.6 left a visible gap under a standing character. No acne at either on the
	# road, the kerb or the crossing markings. The train at this bias is not re-checked yet: its lining is the reason
	# the old value was 16 / 20, and the 26 m box rarely reaches it.
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 0.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 26.0
	add_child(sun)
	var d := Builder.new()
	d.name = "District"
	district = d
	add_child(d)
	d.build()
	var ff := preload("res://world/farfield.gd").new(); ff.name = "FarField"; add_child(ff); ff.build(); far_field = ff
	var ml := preload("res://world/mall.gd").new(); add_child(ml); ml.build(); mall = ml   # east mall, Hotaru v13
	var zn := preload("res://world/zones.gd").new(); zn.name = "Zones"; add_child(zn); zn.build(); zones = zn
	var dn := preload("res://world/daynight.gd").new(); dn.name = "DayNight"; dn.main = self; add_child(dn); daynight = dn
	var rl := preload("res://world/rail.gd").new(); rl.name = "Rail"; add_child(rl); rl.build()
	var nl := preload("res://world/nightlights.gd").new(); nl.name = "NightLights"; add_child(nl); nl.build(); nl.build_lanterns(ff.lantern_xf); night_lights = nl
	add_child(preload("res://world/perf_overlay.gd").new())   # frame-time readout, off unless Quality.perf_overlay
	var rs := preload("res://world/rail.gd").new(); rs.name = "RailSouth"; add_child(rs); rs.build_south()
	var rj := preload("res://world/rail.gd").new(); rj.name = "RailJog"; add_child(rj); rj.build_jog()
	var re := preload("res://world/rail.gd").new(); re.name = "RailEast"; add_child(re); re.build_east()
	var rped := preload("res://world/rail.gd").new(); rped.name = "RailPed"; add_child(rped); rped.build_underpass()
	var rxing := preload("res://world/rail.gd").new(); rxing.name = "RailCrossing"; add_child(rxing); rxing.build_crossing(); crossing = rxing
	var rt := preload("res://world/train.gd").new(); rt.name = "Train"
	rt.cfg = {"board_pos": Vector3(-4.2, -1.6, 38.0), "board_yaw": -90.0, "deck": [11.0, 47.0], "stop_bias": -14.6, "path": [[-18.2, -5.55], [12.0, -5.55], [47.0, -5.55], [72.0, -0.05], [113.9, -0.05], [138.9, -5.55], [150.5, -5.55]], "curve_r": 14.0, "curve_ext": 40.0}
	add_child(rt); rt.build(); train = rt
	# north leg service: x 18, tunnel -> S1 hall -> jog straight, stopping at the S1 platform (no level crossing up there)
	var rt2 := preload("res://world/train.gd").new(); rt2.name = "TrainNorth"
	rt2.cfg = {"x": 18.0, "path": [[-112.0, -5.55], [-46.5, -5.55]], "stop": -67.0, "gate_z": [], "board_pos": Vector3(13.2, -1.6, -58.0), "board_yaw": 90.0, "deck": [-85.0, -49.0], "stop_bias": -12.4}
	add_child(rt2); rt2.build(); train_north = rt2
	# zones.gd owns the outer perimeter (core edge is open to the W/E/S zones)
	_build_outdoor_benches()
	_build_frontage()
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	for it in map.interiors: interior_specs[it.kind] = it
	var have := {}
	closed_doors = 0
	for l in map.lots:
		if l.kind != "numbered" and l.kind != "school": continue
		var kd: String = String(l.name).replace("shop_", "").replace("_exterior", "").replace("station", "metro")
		if l.kind == "school": kd = "school"
		if have.has(kd): continue
		have[kd] = true
		# front of the lot follows the yaw rule (yaw 90 faces -X, -90 faces +X, 180 faces +Z)
		var fdir := Vector3(-1, 0, 0) if int(l.yaw) == 90 else (Vector3(1, 0, 0) if int(l.yaw) == -90 else Vector3(0, 0, 1))
		var dp := Vector3(l.cx, 0, l.cz)
		if fdir.x < 0: dp.x = l.x0 - 0.3
		elif fdir.x > 0: dp.x = l.x1 + 0.3
		else: dp.z = l.z1 + 0.3
		if l.get("door_x") != null and l.get("door_z") != null: dp = Vector3(l.door_x, 0, l.door_z)
		if kd == "school" and l.get("door_x") == null: dp.x = l.cx + 3.0  # opening centre: model local x -3.0, mirrored by yaw 180
		var rp := dp + fdir * 1.9
		if door_closed(dp.x, dp.z): closed_doors += 1
		else: doors.append({"kind": kd, "p": [dp.x, 0, dp.z], "side": 1 if fdir.x >= 0 else -1, "ret": [rp.x, 0, rp.z]})
		if not interior_specs.has(kd): interior_specs[kd] = {"kind": kd, "hx": 3.0, "hz": 3.0, "door_x": 0.0}
	# shell blocks: the installer reports a door trigger per block and one interior spec per layout class
	for dr in district.shell_doors: doors.append(dr)
	for kd in district.shell_specs: interior_specs[kd] = district.shell_specs[kd]
	colliders = JSON.parse_string(FileAccess.get_file_as_string("res://docs/hotaru/colliders-v1/colliders.json"))
	var ffs: Dictionary = ff.inf_specs(); var ffc: Dictionary = ff.inf_colliders()
	for kd in ffs: interior_specs[kd] = ffs[kd]; colliders[kd] = ffc[kd]
	for dr in ff.inf_enter_doors: doors.append(dr)
	for kd in ff.et_specs(): interior_specs[kd] = ff.et_specs()[kd]
	for dr in ff.et_enter_doors: doors.append(dr)
	for dr in ff.far_enter_doors:
		if door_closed(float(dr.p[0]), float(dr.p[2])): closed_doors += 1
		else: doors.append(dr)
	print("DOORS enterable=%d closed_until_leaf=%d" % [doors.size(), closed_doors])
	player = PlayerScript.new()
	var zb: Dictionary = zn.bounds()
	player.fly_bounds = Rect2(zb.x.x, zb.z.x, zb.x.y - zb.x.x, zb.z.y - zb.z.x)
	player.fly_wall_top = zb.top
	var np = load("res://world/net_play.gd").new(); np.name = "NetPlay"; np.player = player; add_child(np)
	np.train = train; np.train_north = train_north
	player.name = "Player"
	add_child(player)
	mall.player = player   # the mall escalators carry whoever stands on a ramp
	var fst = load("res://world/footsteps.gd").new(); fst.name = "Footsteps"; fst.player = player; fst.net = np; add_child(fst)
	district.player_ref = player
	player.global_position = Vector3(0, 0.1, 0)
	var TouchScript = load("res://ui/touch.gd")
	var tc = TouchScript.new()
	tc.dance_pressed.connect(dance_pressed)
	tc.name = "Touch"
	_build_fade()
	add_child(tc)
	player.touch = tc
	mapfly = load("res://ui/mapfly.gd").new(); mapfly.name = "MapFly"; mapfly.player = player; add_child(mapfly); tc.extra = mapfly
	var phost = load("res://ui/phone_host.gd").new(); phost.name = "PhoneHost"; phost.touch = tc; phost.mapfly = mapfly; phost.daynight = daynight; mapfly.phone = phost; add_child(phost); tc.phone_host = phost
	driving = load("res://ui/driving.gd").new(); driving.name = "Driving"; driving.player = player; add_child(driving); tc.drv = driving; driving.touch = tc
	train_cab = load("res://ui/train_cab.gd").new(); train_cab.name = "TrainCab"; train_cab.player = player; train_cab.touch = tc; add_child(train_cab); train_cab.train = train
	var ped := preload("res://world/pedestrians.gd").new(); ped.name = "Pedestrians"; add_child(ped)
	mission = load("res://world/mission.gd").new(); add_child(mission); mission.setup(self)
	if phost != null: phost.mission = mission   # the shop pays out of the same wallet the job fills
	# THE SAVE. Read once here, applied to whatever has just been built; written at moments, never per frame. A save that
	# cannot be read is not a reason to fail to start - save.gd moves it aside and hands back an empty state.
	save_file = load("res://world/save.gd").new(); save_file.name = "Save"; add_child(save_file)
	_apply_save(save_file.read())
	var grb := preload("res://world/grab.gd").new(); grb.name = "Grab"; grb.player = player; grb.net = np; grb.touch = tc
	add_child(grb)
	# V2.0 section 5: districts are registered with their world rectangle and stop being drawn when the player is far
	# away. Nothing is freed, so the trains and the traffic keep their state.
	var stg := preload("res://world/streaming.gd").new(); stg.name = "Streaming"; add_child(stg); streaming = stg
	stg.player = player
	stg.add("mall", ml, 118.0, -180.0, 234.0, -45.0)
	stg.add("rail_east", re, 10.0, 155.0, 200.0, 175.0)
	stg.add("rail_south", rs, -10.0, 10.0, 10.0, 152.0)
	stg.add("rail_jog", rj, 6.0, -52.0, 22.0, -14.0)
	train.player = player
	if train_north != null: train_north.player = player
	traffic = load("res://world/traffic.gd").new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.build(int(Quality.cfg().cars), player)
	bus = preload("res://world/bus_enter.gd").new(); bus.name = "BusEnter"; add_child(bus)
	bus.hud = driving; bus.build(Vector3(18.0, 0.0, 39.0), -90.0)   # at the prop_bus_stop (18, 41.5), door side to the kerb at z 40.5, nose to +X
	var sbumps := preload("res://world/speed_bumps.gd").new(); sbumps.name = "SpeedBumps"; add_child(sbumps)
	car = preload("res://world/car_drive.gd").new(); car.name = "CarDrive"; add_child(car)
	car.hud = driving; car.build(Vector3(5.0, 0.0, 39.5), 90.0)   # parked on the road a few metres behind the bus, nose to -X (away from it)
	mapfly.targets.append({"node": bus, "label": "Bus"})
	if train != null: mapfly.targets.append({"node": train, "label": "Train", "len": train.span(), "dir": train.dir})
	_map_markers()
	tc.sit_pressed.connect(func():
		if player.sitting: player.stand_up(); return
		if player.fly: return
		var seat: Dictionary = train.nearest_seat(player.global_position) if train != null else {}
		if not seat.is_empty():
			player.sit_on(seat.pos)     # a real seat in a car: the anchor from Hotaru's file, not the floor
		else:
			player.sit_here())
	tc.sleep_pressed.connect(func():
		if _sleeping or player.fly: return
		var berth: Dictionary = train.nearest_berth(player.global_position) if train != null else {}
		if not berth.is_empty():
			player.sit_on(berth.pos)
		_sleep())
	tc.view_pressed.connect(func(): player.set_third_person(not player.third_person))
	tc.cam_pressed.connect(func(): Quality.cam_pick((Quality.cam + 1) % Quality.CAM_DISTS.size()))
	Quality.cam_changed.connect(func():
		player.set_view_distance(Quality.cam_dist())
		tc.cbtn.text = "%.1fm" % Quality.cam_dist())
	player.set_view_distance(Quality.cam_dist())
	tc.cbtn.text = "%.1fm" % Quality.cam_dist()
	tc.quality_pressed.connect(func(): Quality.pick((Quality.tier + 1) % Quality.CYCLE))
	Quality.changed.connect(func():
		sun.shadow_enabled = Quality.cfg().shadows and inside_kind == ""
		_apply_look()
		tc.qbtn.text = "Quality: " + String(Quality.cfg().name))
	tc.qbtn.text = "Quality: " + String(Quality.cfg().name)
	_apply_look()
	shadow_casters()
	if OS.get_environment("AL_STATS") != "":
		get_tree().create_timer(1.0).timeout.connect(_stats)
# Shadow casters. 1073 of the scene's 1150 drawable objects were set to cast nothing, which is why the street had no
# shadows even with the map enabled: the sun was drawing an empty shadow map every frame. Everything solid casts now,
# and what is skipped is what cannot contribute: the far field (it lives outside the 26 m box by design), flat ground
# and road markings (a plane's shadow lands on itself), water, the sky sphere and the perimeter meshes. The box does
# the culling, so the cost is only what is actually within 26 m of the player.
func shadow_casters() -> void:
	var n := 0
	var skipped := 0
	for g in find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = g
		var top: Node = gi
		while top.get_parent() != null and top.get_parent() != self: top = top.get_parent()
		if top.name == "FarField":
			skipped += 1; continue
		if gi is MeshInstance3D:
			var mm := gi as MeshInstance3D
			if mm.mesh == null: skipped += 1; continue
			var ab: AABB = mm.mesh.get_aabb()
			if ab.size.y < 0.05 or maxf(ab.size.x, ab.size.z) > 80.0:
				skipped += 1; continue
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		n += 1
	if OS.get_environment("AL_SHADOW_LOG") != "":
		print("SHADOW casters=", n, " skipped=", skipped)

var save_file: Node = null
var _save_beat := 0.0
var _loading := false   # true while a save is being applied: nothing may write while the state is being restored

# WHAT GOES IN THE FILE. A thing is saved if losing it costs the player something they did; scenery the game rebuilds in the
# state it would have been in anyway is left out, which is why no pedestrian, vehicle, timetable, room or door appears here.
func _collect_save() -> Dictionary:
	var d: Dictionary = {}
	if mission != null:
		d["balance"] = int(mission.balance)
		d["owned"] = mission.owned
		# What each keeper has already remarked on. One flag, saved so a keeper does not greet a player he has already noticed
		# as if he had never seen the phone - a town that forgets reads as broken, not as generous.
		d["noticed"] = mission.noticed
		d["mission"] = {"state": String(mission.state), "deadline": float(mission.deadline)}
	if player != null:
		var p: Vector3 = player.global_position
		d["pos"] = [p.x, p.y, p.z]
		d["yaw"] = float(player.yaw)
	d["room"] = inside_kind
	if daynight != null: d["hour"] = float(daynight.hour)
	return d

# THE ROOM A SAVE RESUMES INTO NEEDS ITS PICTURE BEFORE IT IS BUILT. A room built with no doorway photograph fills its
# opening with the loader's dark no-picture shade, and now that enter() reuses the standing room instead of stacking a
# second one, that shade would stay for the whole session. So the photograph is taken first, by the same call the street
# door and the resident path use, and only then is the room built. This is a coroutine and _apply_save does not wait for
# it: the room appears a frame or two later than before, and the player is already standing where the save left them.
func _resume_into(kind: String, back: Vector3) -> void:
	if _door_tex == null:
		var dr := _nearest_door(back)
		if not dr.is_empty() and dr.has("ret"):
			var rp := Vector3(float(dr.ret[0]), float(dr.ret[1]), float(dr.ret[2]))
			var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
			await _snap_door_view(rp, atan2(-(door - rp).x, -(door - rp).z) + PI)
			print("SAVE doorway photograph taken for %s from the door at (%.2f, %.2f)" % [kind, door.x, door.z])
		else:
			print("SAVE no door record with ret for %s, the room will be built without a photograph" % kind)
	enter(kind, back)

func _apply_save(d: Dictionary) -> void:
	if d.is_empty(): return
	_loading = true
	if mission != null:
		mission.balance = int(d.get("balance", 0))
		var ow = d.get("owned", [])
		mission.owned = ow if ow is Array else []
		var nt = d.get("noticed", {})
		mission.noticed = nt if nt is Dictionary else {}
		var ms = d.get("mission", {})
		if ms is Dictionary and not ms.is_empty():
			mission.state = String(ms.get("state", "idle"))
			mission.deadline = float(ms.get("deadline", 0.0))
		if mission.has_method("_show_balance"): mission._show_balance()
		# THE MAP HAS TO KNOW WHERE THE JOB IS. setup() draws the marker before the save is read, so a player who comes back
		# mid-delivery would be pointed at the cafe they already left. Refresh it once the saved state is in place.
		if mission.has_method("_refresh_marker"): mission._refresh_marker()
	if daynight != null and d.has("hour"): daynight.hour = float(d["hour"])
	var pos = d.get("pos", [])
	if player != null and pos is Array and pos.size() == 3:
		player.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		player.yaw = float(d.get("yaw", 0.0))
	# BACK INTO THE ROOM. A player who saved inside the cafe comes back inside the cafe; putting them on the pavement at the
	# room's world coordinates would drop them 300 m out in empty ground, and a save that loses where you were is the thing a
	# player notices even when every number is right. The door's own return point is what the game already uses to walk out,
	# so it is what this uses to walk back in.
	var room_kind := String(d.get("room", ""))
	if room_kind != "" and interior == null:
		var back := Vector3.ZERO
		for dr in doors:
			if String(dr.get("kind", "")) == room_kind and dr.has("ret"):
				back = Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2])); break
		_resume_into(room_kind, back)
		print("SAVE resumed inside '%s'" % room_kind)
	_loading = false
	print("SAVE resumed: balance %d, hour %.2f, room '%s', mission '%s'" % [int(d.get("balance", 0)), float(d.get("hour", 0.0)), String(d.get("room", "")), String(d.get("mission", {}).get("state", "")) if d.get("mission", {}) is Dictionary else ""])

# WRITTEN AT MOMENTS, NOT FRAMES. Called from the places where something the player did becomes true, and from the two
# lifecycle events a phone gives us. The heartbeat in _process is the fallback for a process that is killed outright.
func save_now(why: String) -> void:
	if save_file == null or _loading: return
	var t0: int = Time.get_ticks_msec()
	var ok: bool = save_file.write(_collect_save())
	print("SAVE %s ok=%s %d ms" % [why, str(ok), Time.get_ticks_msec() - t0])

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			save_now("lifecycle %d" % what)

func _stats():
	var rs := RenderingServer
	print("STATS draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

# ENTERING A SHOP. Walking in is the normal way now; the Open button is still there for a tap, and for anyone who
# would rather not walk through. Three numbers do the work:
#   DOOR_SHOW_R  how far away the prompt appears - the same 3.5 m the shop's own door leaves slide open at, so the
#                doorway starts reading as a doorway before you reach it
#   WALK_IN_R    how close the body has to be to the door point to count as crossing the threshold
#   WALK_IN_V    how fast it has to be MOVING TOWARD the door. The pavement is 5.4 m wide and the doors sit on its
#                centre line, so distance alone would suck the player into every shop they walk past. Direction is
#                what separates crossing a doorway from walking along the street in front of it.
const DOOR_SHOW_R := 3.5
const WALK_IN_R := 0.75
const WALK_IN_V := 0.2
# SEAMLESS INTERIORS. A room whose own shell is already standing in the district is built AT that shell, at zero offset and
# the lot's yaw, with the district left visible: you walk through the shell's own door hole into the room, and the street
# through the windows is the street. Her east-town rooms are the lining and her shells are the envelope - measured, the
# room's front plane is the shell's inner front face to 0.0000 m and the room has no front or side wall of its own - so a
# seamless room needs no wall seal, no doorway picture and no teleport. One house for now: H1, whose shell is ET002's lot.
# EVERY EAST TOWN HOUSE IS ENTERED BY WALKING THROUGH ITS DOOR, NOT BY A FADE TO A ROOM 300 m AWAY. It was house 1
# alone; the other three still took the fade path, where one detached room per kind stood in for twenty-odd lots and
# the lookup could only answer "the first room of this kind". Making them all seamless removes that path rather than
# repairing it: no room row, no kind-keyed lookup, no question about which lot's room to return.
# What each of the three needs, counted rather than assumed (tests/_seamdoors.gd, 642 door records):
#   et_house_2_int 21 doors, all with org and yaw, shell_at finds the shell
#   et_house_4_int 20 doors, all with org and yaw, shell_at finds the shell
#   et_house_5_int 21 doors, all with org and yaw, shell_at finds the shell
# THIS CHANGES WHICH HOUSES THE PLAYER WALKS INTO. Before, a door faded the screen and put them in a room built far
# from town; now they walk through the doorway into a room standing inside the lot. That is the point of the work,
# and it is the behaviour change, not a side effect of it.
const SEAMLESS := {"et_house_1_int": true, "et_house_2_int": true, "et_house_4_int": true, "et_house_5_int": true}
var _seamless_armed := false   # true once the body has been inside the seamless room's footprint
var _seamless_room := false    # true while the room the player is in was built in place (et house OR a district lot)
const IN_AMBIENT := Color(0.95, 0.93, 0.90)   # indoor ambient: warm neutral, no sky indoors
const IN_AMBIENT_SCALE := 0.55                # ... and dimmer than the world's, so the room's own lights dominate the floor
var _out_ambient := Color(0.85, 0.88, 0.95)   # the world's ambient, put back on the way out
# A ROOM AT NIGHT IS LIT BY ITS OWN LAMPS. Entering an interior used to pin it to one look - a 0.42 warm ambient and a 0.5
# sun fill that never moved - so 13:00 and 23:00 were the same picture while the street outside was telling the player it
# was dark. No new light and no new shadow map: the same room lights and the same ambient, with the sky's share following
# the hour and the lamps taking over as it goes.
const IN_AMBIENT_NIGHT := Color(1.0, 0.87, 0.74)   # what is left in the room at night: a warm, dim bounce, not the sky
const IN_AMB_NIGHT := 0.30                          # ... at 30% of the daytime energy
const IN_SUN_NIGHT := 0.10                          # the sun fill inside drops to a tenth
const IN_SUN_DAY := 0.5                             # what enter() used to pin it at, kept as the daytime value
var _amb_saved := false
const FADE_T := 0.18        # seconds out, seconds back in: long enough to read as entering, short enough not to feel like a load

# Dance car: the Dance button appears while the player stands in the dance car. The first tap starts the default
# track (techno_128, Marwan's pick) with the first dance loop; each tap after that moves to the next track, and
# walking out of the car stops the music and the dance.
var _dancing := false
func _tick_dance() -> void:
	var t = player.touch
	var near: bool = train != null and not player.fly and train.in_dance_car(player.global_position)
	t.dncbtn.visible = near
	if _dancing and (not near or train == null):
		_dancing = false
		train.stop_music()
		player.dancing = ""
func dance_pressed() -> void:
	if train == null: return
	if _dancing:
		train.next_song()
		return
	_dancing = true
	train.play_song(0)
	player.dancing = str(train.DANCE_CLIPS[train.dance_clip])   # the local player is first person: this is what the other player sees, sent by the net layer
# Zone shadow reach: one comparison a frame, and the sun only changes when the player crosses the zone line.
func _tick_view_distance() -> void:
	if sun == null or player == null: return
	var want: float = _shadow_core
	if SHADOW_EAST_DIST > 0.0 and player.global_position.x > SHADOW_EAST_X:
		want = maxf(_shadow_core, SHADOW_EAST_DIST)
	if not is_equal_approx(want, _shadow_now):
		_shadow_now = want
		sun.directional_shadow_max_distance = want
	if train_north != null and SECOND_CONSIST_CULL_M > 0.0:
		train_north.visible = _dist_to_consist(train_north) < SECOND_CONSIST_CULL_M

# Horizontal distance from the player to the nearest point of a set. A set's node sits at its leading end and the cars
# run backwards along -dir, so the distance to the set is the distance to that segment, not to its origin.
func _dist_to_consist(t: Node3D) -> float:
	var a: Vector3 = t.global_position
	var b: Vector3 = a + Vector3(0.0, 0.0, -float(t.dir) * t.span())
	var ab := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var ap := Vector3(player.global_position.x - a.x, 0.0, player.global_position.z - a.z)
	var l2: float = ab.length_squared()
	var u: float = 0.0 if l2 < 0.0001 else clampf(ap.dot(ab) / l2, 0.0, 1.0)
	return (a + ab * u).distance_to(player.global_position)

func _physics_process(_dt: float) -> void:
	if player == null: return
	_tick_view_distance()
	# THE HEARTBEAT. Two minutes of real time while the player is actually moving, so a process killed outright costs a
	# couple of minutes rather than everything since the last shop. Nothing is written when the player is standing still.
	if save_file != null and player != null:
		var moving: bool = player.velocity.length() > 0.4 if player.get("velocity") != null else false
		if moving:
			_save_beat += _dt
			if _save_beat >= 120.0:
				_save_beat = 0.0
				save_now("heartbeat")
	var t = player.touch
	var in_veh: bool = (car != null and car.state != "out") or (bus != null and bus.state != "out")
	t.sitbtn.visible = not in_veh and not player.fly; t.slpbtn.visible = t.sitbtn.visible and not _sleeping   # Sit / Sleep anywhere
	t.vbtn.visible = t.sitbtn.visible; t.vbtn.text = "1st" if player.third_person else "3rd"
	t.cbtn.visible = t.vbtn.visible and player.third_person   # only means something in third person   # View: the label is the view a tap gives you
	_tick_dance()
	t.sitbtn.text = "Stand" if player.sitting else "Sit"
	if player.fly: t.hint.text = ""; t.hide_open(); return   # free flight: no door prompts or bus
	var want := false
	if car != null and inside_kind == "" and bus.state == "out" and car.tick(player, t, _dt): return
	if car != null and car.state != "out": return
	if bus != null and inside_kind == "" and bus.tick(player, t, _dt): return
	# carriage emergency brake: stand at one of the handles in any car and the prompt offers to pull it
	if train != null and not player.fly:
		var ebh: Dictionary = train.nearest_eb(player.global_position, 2.0)
		if not ebh.is_empty():
			t.hint.text = ""
			t.show_open("Emergency brake")
			if t.take_open(): train.pull_eb(int(ebh.index))
			return
	if inside_kind == "":
		# THE LEAF FOLLOWS THE PLAYER. One doorway is open at a time: the nearest one inside district.LEAF_R, and it closes
		# when the player walks away or another one opens. Driven per lot, so a room's own door moves and no other.
		if district != null and district.has_method("leaf_update"):
			district.leaf_update(player.global_position)
		var near: Dictionary = {}
		var best: float = DOOR_SHOW_R
		for dr in doors:
			var dd: float = player.global_position.distance_to(Vector3(dr.p[0], 0, dr.p[2]))
			if dd < best: best = dd; near = dr
		t.hint.text = ""
		if not near.is_empty():
			if bool(near.get("seamless", false)) or SEAMLESS.has(String(near.kind)):
				# A SEAMLESS LOT IS ENTERED BY WALKING THROUGH ITS DOORWAY. No distance test, no facing test, no Enter
				# button: the wall beside the door blocks because the district's collision blocks, the shut leaf blocks
				# because the leaf body blocks, and the room is built when the body has crossed the opening's plane inside
				# its width and under its head. What remains of this door is its streaming radius and the room it names.
				if not _fading and _aperture_crossing(near): _enter_seamless(near)
				elif best < PREBUILD_R and player.velocity.dot(Vector3(near.p[0] - player.global_position.x, 0.0, near.p[2] - player.global_position.z).normalized()) > 0.3:
					_prebuild_seamless(near)
			else:
				want = true; t.show_open("Enter " + String(near.get("label", near.kind)))
				var ret := Vector3(near.side * 6.2, 0.1, near.p[2])
				if near.has("ret"): ret = Vector3(near.ret[0], 0.1, near.ret[2])
				if not _fading and (_crossing_in(near) or t.take_open()): _enter_fade(String(near.kind), ret)
		if player.sitting:   # outdoors: sit on any bench, Stand up (or just walk) to leave
			want = true; t.show_open("Stand up")
			if t.take_open(): player.stand_up()
		elif not want:
			var bo := 1.5; var bsp := Vector3.ZERO; var found := false
			for sd in outdoor_seats:
				var dd: float = Vector2(player.global_position.x - sd.x, player.global_position.z - sd.z).length()
				if dd < bo: bo = dd; bsp = sd; found = true
			if found:
				want = true; t.show_open("Sit")
				if t.take_open(): player.sit_on(bsp)
	else:
		# EAST TOWN HOUSE DOORS: stand at one and the button opens or shuts it. The leaf is the door and its collider
		# moves with it, so a shut door stops the player and an open one lets them through. Shown before anything else
		# in reach, because a shut door is what the player meets first.
		# SHOP DOORS: the same button, the same radius, on the far shops whose leaves slide aside.
		if far_field != null and far_field.has_method("far_door_near"):
			var fdn: Array = far_field.far_door_near(player.global_position, 2.2)
			if not fdn.is_empty():
				want = true
				var fdn_open: bool = far_field.far_door_is_open(int(fdn[0]))
				t.show_open("Shut the door" if fdn_open else "Open the door")
				if t.take_open(): far_field.far_door_toggle(int(fdn[0]))
		if far_field != null and far_field.has_method("et_door_near"):
			var edn: Array = far_field.et_door_near(player.global_position, 1.35)
			if not edn.is_empty():
				want = true
				var eopen: bool = far_field.et_door_is_open(int(edn[0]), int(edn[1]))
				t.show_open("Shut the door" if eopen else "Open the door")
				if t.take_open(): far_field.et_door_toggle(int(edn[0]), int(edn[1]))
		if _seamless_room:
			# ARMED ONLY ONCE THE BODY IS ACTUALLY INSIDE. Entry happens at the door point, which is outside the room's
			# footprint, so a test that fires on the next frame would throw the room away the instant it was built - it
			# did, once, and the room rebuilt every frame. The room ends when the body has been inside and then is not.
			if _in_seamless_volume(): _seamless_armed = true
			elif _seamless_armed:
				exit_interior()
				return
		t.hint.text = inside_kind
		var sp: Dictionary = interior_specs[inside_kind]
		# THE ROOM'S OWN FRAME, NOT A WORLD DELTA. interior carries the lot's yaw (it.transform is Basis(UP, yaw)), so a
		# world delta is mirrored on a rotated lot: on house 2 (yaw 180) a player at the back of the room read lp.z
		# -2.09, matched the door zone, and the room unloaded itself under him. to_local is the frame every number below
		# is written in: front_z, door_x, the link points and the window holes.
		var lp: Vector3 = interior.to_local(player.global_position)
		var target := ""
		if sp.has("links") and nested_parent == "":
			for lk in sp.links:
				var dx: float = absf(lp.x - float(lk.x)); var dz: float = absf(lp.z - float(lk.z))
				if link_block == String(lk.kind):
					if dx > 1.4 or dz > 1.2: link_block = ""
					continue
				if dx < 0.9 and dz < 1.1:
					want = true; t.show_open("Open " + String(lk.kind))
					if t.take_open():
						enter_nested(String(lk.kind), Vector3(lk.back[0], lk.back[1], lk.back[2]))
					return
		# THE DOOR'S OWN NUMBERS, NOT THE ROOM'S HALF SIZE. front_z is the kit's front inner face (the shops sit
		# 1.1130 deeper than the houses) and door_tol is the door's half-width plus a margin, so the prompt and the
		# walk-through test are about the opening rather than about a 2.4 m span of wall beside it.
		var fz: float = float(sp.get("front_z", -float(sp.hz)))
		var dtol: float = float(sp.get("door_tol", 1.2))
		# THE HOUSE DOOR COMES FIRST WHEN IT IS IN REACH. Standing at the door is standing at the door: the one button
		# offers the leaf before it offers the way out, because a shut door is what you meet first.
		if interior.door != null and interior.door.distance_to(lp) < 1.35:
			want = true
			t.show_open("Shut the door" if not interior.door.shut else "Open the door")
			if t.take_open(): interior.door.toggle()
			return
		# THE DOOR CLOSES FROM BOTH SIDES. Standing at the doorway from inside, the button is the door's: open it when it
		# is shut, shut it when it is open. Walking through still exits (out_walk below), so this prompt never traps the
		# player in the room. One radius, the same one the street side uses, so the prompt appears at the door and nowhere
		# in the middle of the room.
		if far_field != null and far_field.has_method("et_door_near"):
			var edn_in: Array = far_field.et_door_near(player.global_position, 1.35)
			if not edn_in.is_empty():
				want = true
				var ein_open: bool = far_field.et_door_is_open(int(edn_in[0]), int(edn_in[1]))
				t.show_open("Shut the door" if ein_open else "Open the door")
				if t.take_open(): far_field.et_door_toggle(int(edn_in[0]), int(edn_in[1]))
				return
		if lp.y < 1.0 and lp.z < fz + 0.5 and absf(lp.x - float(sp.door_x)) < dtol:
			want = true; t.show_open("Go outside")
			# the same rule on the way out: stand at the door and walk through it, or tap
			var indir: Vector3 = (interior.global_transform.basis.inverse() * player.input_dir())
			var out_walk: bool = lp.z < fz + 0.3 and indir.z < -WALK_IN_V
			if not _fading and (out_walk or t.take_open()):
				_leave_fade()
		# WINDOWS: THE SAME PROMPT THE DOORS USE. One way of touching things in a room, not two: stand at a window and
		# the one button offers it. It acts on the whole room, because a room's windows shut together - the panes go dark
		# and the room's own surfaces dim (interior.gd). The door wins when both are in reach: standing at the door is
		# standing at the way out, and "Go outside" is the answer there.
		if not want and interior != null and interior.has_method("set_windows_shut") and not interior._holes.is_empty():
			var best_w := 1.6
			var at_window := false
			for h in interior._holes:
				var wx: float = (float(h[0]) + float(h[1])) * 0.5
				if absf(wx - float(sp.door_x)) < 1.0: continue   # the doorway is not a window
				var ddx: float = absf(lp.x - wx)
				var ddz: float = absf(lp.z - float(h[3]))
				if ddx < 1.7 and ddz < best_w: best_w = ddz; at_window = true
			if at_window:
				want = true
				t.show_open("Open the windows" if interior.windows_shut else "Shut the windows")
				if t.take_open(): interior.set_windows_shut(not interior.windows_shut)
		# THE LIGHT SWITCH: one plate beside the front door in every house, the same single prompt as everything else.
		if not want and interior != null and interior.has_method("set_lights_on") and interior.switch_pos != Vector3.ZERO:
			var sw: Vector3 = interior.global_transform * interior.switch_pos
			if Vector2(player.global_position.x - sw.x, player.global_position.z - sw.z).length() < 1.2:
				want = true
				t.show_open("Turn off the lights" if interior.switch_on else "Turn on the lights")
				if t.take_open(): interior.set_lights_on(not interior.switch_on)
	if inside_kind != "" and interior != null:   # sit on a chair: a Sit button near any chair, Stand up while seated
		if player.sitting:
			want = true; t.show_open("Stand up")
			if t.take_open(): player.stand_up()
		elif not want and inside_kind == "phone" and not interior.stands.is_empty():
			var bst := 0.45; var bi := -1   # the stand you look at (within 2.4 m, 26 degrees of the view centre): wall rows are stacked, so distance alone cannot tell them apart
			var cpos: Vector3 = player.cam.global_position; var cfw: Vector3 = -player.cam.global_transform.basis.z
			for st in interior.stands:
				var dv: Vector3 = st.p + Vector3(0, 0.08, 0) - cpos
				if dv.length() > 2.4: continue
				var ang: float = cfw.angle_to(dv)
				if ang < bst: bst = ang; bi = int(st.idx)
			if bi >= 0 and bi < _catalog().size():
				var ph: Dictionary = _catalog()[bi]
				want = true; t.show_open("Try " + String(ph.name))
				if t.take_open(): phone_host_try(ph)   # free trial
		if not want and inside_kind == "home" and interior.upstairs and not _sleeping:   # Sleep at the bedroom bed: fade to black, wake at a random morning hour
			var bedw: Vector3 = interior.global_position + Vector3(2.6, 3.41, 1.67)
			if Vector2(player.global_position.x - bedw.x, player.global_position.z - bedw.z).length() < 2.4 and absf(player.global_position.y - (bedw.y - 0.6)) < 1.6:
				want = true; t.show_open("Sleep")
				if t.take_open(): _sleep()
		if not want:
			var best := 1.2
			var bs: Dictionary = {}
			for sd in interior.seats:
				var dd: float = Vector2(player.global_position.x - sd.p.x, player.global_position.z - sd.p.z).length()
				if dd < best: best = dd; bs = sd
			if not bs.is_empty():
				want = true; t.show_open("Sit")
				if t.take_open(): player.sit_on(bs.p)
	if not want:
		t.hide_open(); t._open = false

# ---- walking through a doorway -----------------------------------------------------------------------------------
# The room is built 300 m away with the district hidden, so the swap itself is instant; the fade is what makes it
# read as a doorway rather than a teleport. It is also the only thing on screen for two frames, so it stays a plain
# black rect and costs one draw while it is up.
func _build_fade() -> void:
	var layer := CanvasLayer.new(); layer.name = "Fade"; layer.layer = 128; add_child(layer)
	fade_rect = ColorRect.new(); fade_rect.name = "FadeRect"
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.anchor_right = 1.0; fade_rect.anchor_bottom = 1.0
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade_rect)

func _fade_to(a: float) -> void:
	if fade_rect == null: return
	var tw := create_tween(); tw.tween_property(fade_rect, "color:a", a, FADE_T)
	await tw.finished

# A ROOM IS BUILT ONCE PER LOT AND KEPT. Measured on fa456ce: building a house room costs 26.00 to 33.62 ms of CPU,
# and it was thrown away on every exit and rebuilt on every entry - 32.74 ms for walking out and back in. The budget
# set before those numbers were taken (tests/FRAME-BUDGET.txt) is one frame, 16.67 ms, so the build cannot happen
# while the player is at the door at all. It happens at PREBUILD_R, before they get there, and the room is kept for
# the lot it belongs to, out of the tree and costing no physics until it is walked into.
const PREBUILD_R := 7.0        # metres from the door. At a walk the player covers that in over a second; the build is 34 ms
var _room_cache: Node3D = null
var _room_cache_key := ""
func _lot_key_m(org: Vector3) -> String:
	return "%d:%d" % [roundi(org.x * 1000.0), roundi(org.z * 1000.0)]

# A KEPT ROOM IS PARKED, NOT DETACHED. The first version took it out of the tree with remove_child and the scene
# answered with 101 "not inside the tree" transform errors and a stall, because a built room has nodes that expect
# to be somewhere. Parked instead: not drawn, not processed, and every collision shape disabled, so it costs no
# physics and no lights while it waits. Entering it is the same walk in reverse.
func _park_room(it: Node3D) -> void:
	it.visible = false
	it.process_mode = Node.PROCESS_MODE_DISABLED
	for c in it.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = true

func _unpark_room(it: Node3D) -> void:
	it.visible = true
	it.process_mode = Node.PROCESS_MODE_INHERIT
	for c in it.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = false

# Everything that costs the 26 to 34 ms, in one place, so the entry path and the pre-build path build the same room.
func _build_seamless_room(dr: Dictionary) -> Node3D:
	var kind := String(dr.kind)
	if not kind_idx.has(kind): kind_idx[kind] = kind_idx.size()
	var org := Vector3(float(dr.org[0]), 0.0, float(dr.org[2]))
	var yaw := float(dr.get("yaw", 0.0))
	var it: Node3D = InteriorScript.new()
	it.seamless = true
	it.door_tex = null                       # no picture: the doorway looks onto the real street
	it.transform = Transform3D(Basis(Vector3.UP, yaw), org)
	add_child(it)
	# THE ROOM'S OWN COPY OF THE SPEC: the threshold is the lot's, not the layout's, so two offices in different towers do
	# not share one number.
	var sp: Dictionary = (interior_specs[kind] as Dictionary).duplicate()
	if dr.has("threshold"): sp["threshold"] = float(dr.threshold)
	if dr.has("floor_out"): sp["floor_out"] = float(dr.floor_out)
	sp["floor_prebuilt"] = true     # the district laid the lot's floor with the world; the room does not lay a second
	# TWO THINGS THE DETACHED ROOM NEVER NEEDED AND THE SEAMLESS ONE DOES. shell_present tells the builder the shell
	# standing around this room is the caller's, so the room is built alone and does not pull in a second copy of the
	# shell to answer about. room_lift 0.2400 is measured, not chosen: with it the room's floor lands on the sill at
	# y 0.5000, and without it the floor sits 0.2400 below the threshold the player is standing on. Both were measured
	# on the detached room at (300 + idx*40, 0, 600) and are the same numbers here because it is the same room.
	# NOT shell_present. It was in this spec for one run and the render showed why it cannot be: with the shell the
	# caller's, the room builds no shell of its own, and _enter_seamless hides the district's copy while the body is
	# inside - so the house had no walls at all and the sea was visible through the back of the room. The room builds
	# its own shell; the district's is hidden; one shell, and it is the one the player is inside.
	sp["room_lift"] = 0.2400
	if not it.build(kind, sp, colliders):
		it.queue_free(); return null
	return it

# BUILD IT WHILE THEY ARE STILL WALKING. Called from the door scan when the nearest seamless door is inside
# PREBUILD_R and the player is heading for it, so the frame that costs 34 ms lands on empty street rather than on
# the threshold. One room is kept: a second lot frees the first, because the point is to avoid a hitch, not to hold
# 84 rooms in memory on a phone.
func _prebuild_seamless(dr: Dictionary) -> void:
	if interior != null or _seamless_room: return
	if not dr.has("org"): return
	var org := Vector3(float(dr.org[0]), 0.0, float(dr.org[2]))
	var key := _lot_key_m(org)
	if _room_cache != null and is_instance_valid(_room_cache) and _room_cache_key == key: return
	if _room_cache != null and is_instance_valid(_room_cache): _room_cache.queue_free()
	_room_cache = null; _room_cache_key = ""
	var it := _build_seamless_room(dr)
	if it == null: return
	_park_room(it)            # built and complete, and costing nothing until someone walks into it
	_room_cache = it; _room_cache_key = key

# Build the room where its shell already stands. No fade, no hide, no photograph, no teleport: the player walks in.
func _enter_seamless(dr: Dictionary) -> void:
	if interior != null: return
	var kind := String(dr.kind)
	if not dr.has("org"):
		push_error("seamless %s: the door carries no lot origin, so the room cannot be placed; not entering" % kind)
		return
	var org := Vector3(float(dr.org[0]), 0.0, float(dr.org[2]))
	var yaw := float(dr.get("yaw", 0.0))
	var key := _lot_key_m(org)
	var it: Node3D = null
	if _room_cache != null and is_instance_valid(_room_cache) and _room_cache_key == key:
		it = _room_cache; _room_cache = null; _room_cache_key = ""
		_unpark_room(it)       # built on the way here; entering it is turning it back on, not a build
	else:
		if _room_cache != null and is_instance_valid(_room_cache): _room_cache.queue_free()
		_room_cache = null; _room_cache_key = ""
		it = _build_seamless_room(dr)
		if it == null: return
	interior = it; inside_kind = kind
	_seamless_armed = false
	_ap_has = false
	_seamless_room = true
	return_pos = Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2])) if dr.has("ret") else player.global_position
	player.indoor = true
	# THE WORLD IS NOT SWAPPED. District stays visible, Environment untouched, fog untouched: outdoors keeps its own light
	# and the room gets the daylight that comes through the shell's openings plus its own lamps. That is the whole point of
	# seamless - there is one world, and the room is in it.
	if mission != null: mission.on_enter(kind, it)
	# THE DISTRICT'S SHELL STEPS ASIDE. Two coincident copies of the same mesh is a z-fighting risk a still frame will not
	# show, and only one of them carries the interior AO model: the room's own baked copy. Outside, the district's instance
	# is the right one - world-lit, and the same exterior the street already had. So it is hidden while the body is inside
	# and restored on the way out, by lot origin rather than by index.
	if far_field != null and far_field.has_method("shell_at"):
		print("SEAMLESS %s: district shell at the lot %s" % [kind, "hidden" if far_field.shell_at(org, true) else "NOT FOUND, two coincident shells remain"])
	# AND THE HOUSE'S OWN BOX STEPS ASIDE TOO. Hiding the drawn shell leaves the far field's solid box for this lot in
	# the collision world, and it closes the doorway from the inside: measured on 801d820, a body driven at the open
	# door did not move at all, pressed against a box face at room-local z -2.4380. Off while the body is in the room,
	# back on the moment it walks out, by lot origin.
	if far_field != null and far_field.has_method("shell_solid_at"):
		print("SEAMLESS %s: lot collision %s" % [kind, "off, the room can be walked into" if far_field.shell_solid_at(org, false) else "NOT FOUND, the house box still closes the door"])
	print("SEAMLESS %s built at lot %.4f, %.4f yaw %.4f, district visible, no door picture" % [kind, org.x, org.z, yaw])

# Inside a seamless room is a place, not a state a function set: the room's own footprint decides it, with 33 mm of
# hysteresis past the front plane so crossing the threshold out is what ends it and standing in the doorway does not.
func _in_seamless_volume() -> bool:
	if interior == null: return false
	var lp: Vector3 = interior.to_local(player.global_position)
	# THE FRONT BOUND SITS OUTSIDE THE DOOR PLANE, NOT INSIDE THE ROOM. It was -2.30, 0.114 m inside the door
	# plane at -2.414, and a body can be stopped short of it: measured on kit 4, the body stops at local z -2.491,
	# so it never armed, the exit never fired, and the room stayed loaded after the player walked out. -2.60 is
	# past the door plane and short of the street.
	return absf(lp.x) <= 2.90 and lp.z >= -2.60 and lp.z <= 3.40 and lp.y >= -0.60 and lp.y <= 6.20

func _enter_fade(kind: String, ret: Vector3) -> void:
	if far_field != null and far_field.has_method("far_open_for"): far_field.far_open_for(kind)
	if _fading: return
	_fading = true
	await _fade_to(1.0)
	if OS.get_environment("AL_NO_DOORVIEW") == "1": _door_tex = null   # test switch: the doorway as it looked before this
	else: await _snap_door_view(ret, player.yaw + PI)
	enter(kind, ret)
	await _fade_to(0.0)
	_fading = false

# The street you came from, photographed from the doorway while the screen is black. It goes into the room's own door
# hole: the interiors are built 300 m out where there is nothing but the bare ground plane, so without this the doorway
# shows green ground and sky instead of the street. One offscreen frame per entry, and one extra draw while inside.
func _snap_door_view(ret: Vector3, yaw: float) -> void:
	_door_tex = null
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.own_world_3d = false
	sv.world_3d = get_world_3d()
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	var cam := Camera3D.new()
	cam.fov = 70.0; cam.near = 0.05; cam.far = 600.0
	sv.add_child(cam)
	cam.global_position = Vector3(ret.x, ret.y + 1.55, ret.z)
	cam.global_rotation = Vector3(-0.04, yaw, 0.0)
	# NOBODY IN THE PICTURE. A walking body caught in this one still frame reads as a statue standing in the doorway, and the
	# player's own body can stand in it too. Every character root is hidden for the frame and put back afterwards, whatever
	# the frame ends up holding: this runs under the fade, so the street is never seen without them.
	var hidden: Array = []
	var ped := get_node_or_null("Pedestrians")
	if ped is Node3D: hidden.append(ped)
	if player is Node3D: hidden.append(player)
	for g in ["characters", "actors"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and not hidden.has(n): hidden.append(n)
	for n in hidden: (n as Node3D).visible = false
	for i in 4: await get_tree().process_frame
	var img: Image = sv.get_texture().get_image()
	for n in hidden: (n as Node3D).visible = true
	if img != null and img.get_width() > 0: _door_tex = ImageTexture.create_from_image(img)
	sv.queue_free()

func _leave_fade() -> void:
	if _fading: return
	_fading = true
	await _fade_to(1.0)
	exit_interior()
	await _fade_to(0.0)
	_fading = false

# Is the player crossing this threshold, as opposed to standing near it or walking past it? Close to the door point
# AND moving toward the shop. The inward direction is the door point minus the spot the player is put back on when
# they come out, which every door in the map already carries; the fallback is the side flag.
func _crossing_in(dr: Dictionary) -> bool:
	var p := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
	if flat.distance_to(p) > WALK_IN_R: return false
	# outward = the way the door faces; every door carries the spot the player is put back on when they come out,
	# 1.9 m along that line, so the vector between the two is the door's own normal.
	var outward := Vector3(float(dr.get("side", 1)), 0.0, 0.0)
	if dr.has("ret"):
		var r := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
		if r.distance_to(p) > 0.01: outward = (r - p).normalized()
	return player.input_dir().dot(-outward) > WALK_IN_V

# THE APERTURE. Did the body cross this doorway's plane, inside the opening, between the last physics frame and this
# one? The plane is the door's own: its outward normal is the vector from the door point to the spot the player is put
# back on when they leave, which every door in the map already carries. Width and head come from the lot's own wall,
# measured when the district built it (dr.dw, dr.head, dr.threshold). Nothing here looks at distance or facing.
var _ap_prev := Vector3.ZERO
var _ap_has := false
func _aperture_crossing(dr: Dictionary) -> bool:
	var p := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var outward := Vector3(float(dr.get("side", 1)), 0.0, 0.0)
	if dr.has("ret"):
		var r := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
		if r.distance_to(p) > 0.01: outward = (r - p).normalized()
	var now := Vector3(player.global_position.x, 0.0, player.global_position.z)
	if not _ap_has:
		_ap_prev = now; _ap_has = true
		return false
	var s0: float = (_ap_prev - p).dot(outward)      # > 0 is outside, on the street side
	var s1: float = (now - p).dot(outward)
	var crossed: bool = s0 > 0.0 and s1 <= 0.0
	_ap_prev = now
	if not crossed: return false
	var lateral: float = absf((now - p).dot(Vector3(-outward.z, 0.0, outward.x)))
	var half: float = float(dr.get("dw", 0.98)) * 0.5 - 0.02
	var feet: float = player.global_position.y
	var thr: float = float(dr.get("threshold", 0.0))
	var head: float = float(dr.get("head", 0.0))
	var inside: bool = lateral <= half and feet >= thr - 0.25 and (head <= 0.0 or feet <= head - 0.10)
	print("APERTURE %s: crossed at lateral %.3f of %.3f, feet %.4f, opening %.4f..%.4f -> %s" % [String(dr.get("label", dr.get("kind", "?"))), lateral, half, feet, thr, head, ("enter" if inside else "no entry, that is wall")])
	return inside

# The interior's light for the current hour. Called on entry and from daynight.apply() while the player is inside, so a room
# changes with the clock the same way the street does. Quality's indoor ambient knob still scales the daytime level.
func apply_interior_light() -> void:
	if interior == null or inside_kind == "": return
	if _seamless_room:
		# one world: the street's light is the room's light, nothing to swap. The room's own lamps still follow the hour,
		# though - skipping that would leave a seamless room at its construction energy every night.
		var dd: float = 1.0
		if daynight != null and daynight.get("daylight") != null: dd = clampf(float(daynight.daylight), 0.0, 1.0)
		if interior.has_method("set_daylight"): interior.set_daylight(dd)
		return
	var d: float = 1.0
	if daynight != null and daynight.get("daylight") != null: d = clampf(float(daynight.daylight), 0.0, 1.0)
	env.ambient_light_color = IN_AMBIENT.lerp(IN_AMBIENT_NIGHT, 1.0 - d)
	env.ambient_light_energy = float(Quality.cfg().int_ambient) * IN_AMBIENT_SCALE * lerpf(IN_AMB_NIGHT, 1.0, d)
	sun.light_energy = IN_SUN_DAY * lerpf(IN_SUN_NIGHT, 1.0, d)
	if interior.has_method("set_daylight"): interior.set_daylight(d)

# ONE RESIDENT GOING INSIDE. Builds the room that building already has, if it is not up, and puts the body in it at the
# room's own spawn point. It does not touch the player, the district, the fade or the return position: the street keeps
# its light and the resident is simply in the room. This exists for the single door in world/pedestrians.gd, not as a
# general path for residents into buildings.
var resident_rooms := {}   # kind -> the room a resident went into, kept so the door probe can look at it
var _resident_building := {}   # kinds whose room is being built right now: two residents can arrive together
# The door whose own point is nearest `at`: the resident arrives at a landing waypoint on the pavement, and the picture
# in the room's doorway has to be taken from that building's door, not from wherever the resident happened to stop.
func _nearest_door(at: Vector3) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for d in doors:
		var p := Vector3(float(d.p[0]), 0.0, float(d.p[2]))
		var dd: float = Vector2(p.x - at.x, p.z - at.z).length()
		if dd < best_d: best_d = dd; best = d
	return best

func resident_enter(kind: String, model: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var it = null
	if interior != null and String(inside_kind) == kind: it = interior
	if it == null and resident_rooms.has(kind) and is_instance_valid(resident_rooms[kind]):
		it = resident_rooms[kind]
	if it == null and _resident_building.has(kind):
		# TWO RESIDENTS CAN REACH THE SAME DOOR TOGETHER. Building this room takes an await (the doorway photograph), so
		# without this the second caller finds no room yet and builds its own: measured, two cafe rooms for two residents.
		# Wait for the one already being built instead.
		while _resident_building.has(kind): await get_tree().process_frame
		if resident_rooms.has(kind) and is_instance_valid(resident_rooms[kind]): it = resident_rooms[kind]
	if it == null:
		_resident_building[kind] = true
		if not kind_idx.has(kind): kind_idx[kind] = kind_idx.size()
		var idx: int = kind_idx[kind]
		# THE ROOM NEEDS THE STREET IN ITS DOORWAY. Built without a photograph, the loader fills the opening with its dark
		# no-picture shade, which reads as a black hole where the door should be - seen on the first resident's room. So the
		# same photograph the player's entry takes is taken here first, from this building's own door, looking out.
		if at != Vector3.ZERO:
			var dr := _nearest_door(at)
			if not dr.is_empty() and dr.has("ret"):
				var rp := Vector3(float(dr.ret[0]), float(dr.ret[1]), float(dr.ret[2]))
				var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
				await _snap_door_view(rp, atan2(-(door - rp).x, -(door - rp).z) + PI)
				print("RESIDENT doorway photograph taken for %s from the door at (%.2f, %.2f)" % [kind, door.x, door.z])
		it = InteriorScript.new()
		it.position = Vector3(300.0 + idx * 40.0, 0, 600.0)
		it.door_tex = _door_tex
		add_child(it)
		if not it.build(kind, interior_specs[kind], colliders):
			it.queue_free(); _resident_building.erase(kind); return null
		resident_rooms[kind] = it
		_resident_building.erase(kind)
	if it == null: return null
	resident_rooms[kind] = it
	var ch = load("res://actors/character.gd").new()
	it.add_child(ch)
	if not ch.setup(1.0, model):
		ch.queue_free(); return it
	ch.global_position = it.spawn_point()
	print("RESIDENT %s is inside %s at (%.3f, %.3f, %.3f)" % [model, kind, ch.global_position.x, ch.global_position.y, ch.global_position.z])
	return it

# THE PLAYER LANDS ON CLEAR FLOOR. A resident who walks into a shop stands on the room's own spawn point, which is the same
# point the player lands on, so walking in behind them put the camera inside their body: measured at the konbini, where the
# shop worker's box (x 0.41..1.93, z -2.48..-2.15) contained the camera at (1.17, -2.29). Anyone that close is stepped
# sideways along the room's width, inside its walls, and left facing the way they were.
const CLEAR_R := 1.2
func _clear_landing(it: Node3D, at: Vector3) -> void:
	if it == null: return
	var sp: Dictionary = interior_specs.get(inside_kind, {})
	var hx := float(sp.get("hx", 3.0))
	var moved := 0
	for p in get_tree().get_nodes_in_group("people"):
		var n := p as Node3D
		if n == null or not is_instance_valid(n) or not it.is_ancestor_of(n): continue
		var d: Vector3 = n.global_position - at
		d.y = 0.0
		if d.length() >= CLEAR_R: continue
		var side := 1.0 if d.x >= 0.0 else -1.0
		var lx: float = n.global_position.x - it.global_position.x + side * 1.6
		lx = clampf(lx, -hx + 0.6, hx - 0.6)
		n.global_position = Vector3(it.global_position.x + lx, n.global_position.y, n.global_position.z)
		moved += 1
	if moved > 0: print("LANDING moved %d off the spawn point in %s" % [moved, inside_kind])

# A ROOM FOR THIS KIND THAT IS ALREADY STANDING. enter() used to build unconditionally, so a player who re-entered the
# house they had resumed in got a second room at the same coordinates: measured, +1 kit, +1 picture, +36 colliders and
# +2 lights per entry, and nothing freed the one before it. resident_enter() has always reused the standing room; this
# is the same rule for the player's own door. Seamless rooms belong to a lot, not to the room row, so they are not
# offered here: they carry the lot's threshold and must not stand in for a layout room.
func _standing_room(kind: String) -> Node3D:
	for c in get_children():
		if not (c is Node3D): continue
		var k = c.get("kind")
		if k == null or String(k) != kind: continue
		if bool(c.get("seamless")): continue
		return c as Node3D
	return null

func enter(kind: String, ret: Vector3) -> void:
	if player != null and player.sitting: player.stand_up()
	if not kind_idx.has(kind): kind_idx[kind] = kind_idx.size()
	var idx: int = kind_idx[kind]
	var it: Node3D = null
	# ONE ROOM PER KIND. A resident may already have gone into this building, and that room is standing at this very
	# position with the resident inside it. Building a second one here would put two rooms in the same place and leave the
	# resident in the one the player cannot see.
	if resident_rooms.has(kind) and is_instance_valid(resident_rooms[kind]):
		it = resident_rooms[kind]
	if it == null:
		it = _standing_room(kind)
	if it == null:
		it = InteriorScript.new()
		it.position = Vector3(300.0 + idx * 40.0, 0, 600.0)
		it.door_tex = _door_tex
		add_child(it)
		if not it.build(kind, interior_specs[kind], colliders):
			it.queue_free(); return
	interior = it; inside_kind = kind; return_pos = ret
	if save_file != null: save_now("entered %s" % kind)
	if mission != null: mission.on_enter(kind, it)
	district.visible = false; far_field.visible = false
	# AND THE OUTER ZONES. Rooms are built in a row at x = 300 + 40 per kind, which puts them out over the west zone's
	# ground and sea. The district and the far field were hidden on entry and this was not, so a room could have a slab of
	# olive terrain standing in the middle of it: in the phone shop it filled half the frame from floor to ceiling.
	if zones != null: zones.visible = false
	# THE AMBIENT INSIDE. The world's ambient is a cool sky bounce - Color(0.85, 0.88, 0.95) - which is right outdoors and
	# is why daylight whites are not yellow. Indoors there is no sky, and at 0.45 it was the strongest light on the floor:
	# it pulled every floor texture cool, so three tan variants rendered blue and 2 counts apart. Warm it toward neutral
	# and drop it so the room's own lights do the work, and put the world colour back on the way out, since it is the
	# same Environment object the street is lit by.
	if not _amb_saved: _out_ambient = env.ambient_light_color; _amb_saved = true
	apply_interior_light()
	env.fog_enabled = false
	player.indoor = true
	player.teleport(it.spawn_point())
	player.yaw = PI
	_clear_landing(it, player.global_position)

var nested_parent := ""
var nested_back := Vector3.ZERO
var link_block := ""

# Rooms linked from another interior (school corridor -> classroom, gym). Wiring choice by me, Hotaru left the stitching open.
var nested_busy := false

func enter_nested(kind: String, back_local: Vector3) -> void:
	if nested_busy: return
	nested_busy = true
	var parent := inside_kind; var ret := return_pos
	# THE ROOM YOU ARE LEAVING IS THE PICTURE IN THE NEXT ROOM'S DOOR. Without this the classroom's doorway shows the street
	# outside the building, because the photo is only taken when entering from the street. One extra frame, under the fade.
	if interior != null:
		var at: Vector3 = interior.global_position + back_local
		await _snap_door_view(at, player.yaw + PI)
	interior.queue_free(); interior = null; inside_kind = ""
	enter(kind, ret)
	if interior == null:   # the room failed to build (missing model): put the player back outside instead of leaving them
		nested_parent = ""; exit_interior(); return   # standing at the interior origin with the district hidden
	nested_parent = parent; nested_back = back_local
	nested_busy = false

# A room a resident is standing in outlives the player's visit: the player leaving must not delete the resident.
func _is_resident_room(it: Node) -> bool:
	for k in resident_rooms:
		if resident_rooms[k] == it: return true
	return false

func exit_interior() -> void:
	if _seamless_room:
		# walked out: the body is already on the street, the world was never swapped and the room is the only thing to drop
		player.indoor = false
		_seamless_armed = false
		_seamless_room = false
		if far_field != null and interior != null and far_field.has_method("shell_at"):
			far_field.shell_at(interior.global_position, false)
		if far_field != null and interior != null and far_field.has_method("shell_solid_at"):
			far_field.shell_solid_at(interior.global_position, true)
		# KEPT, NOT FREED. Walking out and back in used to cost a full rebuild (32.74 ms measured). The room goes out of
		# the tree so it costs no physics and draws nothing, and the lot's own box comes back on above, so the street
		# outside behaves exactly as it did before anyone went in.
		if interior != null and not _is_resident_room(interior):
			var keep := interior
			var k := _lot_key_m(keep.global_position)
			_park_room(keep)
			if _room_cache != null and is_instance_valid(_room_cache): _room_cache.queue_free()
			_room_cache = keep; _room_cache_key = k
		interior = null; inside_kind = ""
		if mission != null: mission.on_exit()
		return
	if nested_parent != "":
		var parent := nested_parent; var back := nested_back; var ret := return_pos; var parent_link_kind := inside_kind
		nested_parent = ""
		interior.queue_free(); interior = null; inside_kind = ""
		enter(parent, ret)
		player.teleport(interior.global_position + back + Vector3(0, 0.1, 0))
		player.yaw = PI
		link_block = parent_link_kind
		return
	player.teleport(return_pos)
	player.yaw = 0.0
	player.indoor = false
	district.visible = true; far_field.visible = true
	if zones != null: zones.visible = true
	sun.light_energy = 0.6
	env.ambient_light_energy = 0.45
	env.ambient_light_color = _out_ambient; _amb_saved = false
	env.fog_enabled = true
	if interior != null and not _is_resident_room(interior): interior.queue_free()
	interior = null; inside_kind = ""
	if mission != null: mission.on_exit()
	if save_file != null: save_now("left the room")


# invisible walls just outside the last ground on every side, so walking off the map stops you instead of dropping you under the world
const EDGE_X0 := -340.0; const EDGE_X1 := 451.0; const EDGE_Z0 := -190.0; const EDGE_Z1 := 261.0   # core edge, only used for the zone-less build

func _build_perimeter() -> void:
	var body := StaticBody3D.new(); body.name = "Perimeter"; add_child(body)
	var t := 4.0; var h := 60.0; var w := EDGE_X1 - EDGE_X0 + 2.0 * t; var d := EDGE_Z1 - EDGE_Z0 + 2.0 * t
	var cx := (EDGE_X0 + EDGE_X1) * 0.5; var cz := (EDGE_Z0 + EDGE_Z1) * 0.5
	for spec in [[Vector3(cx, 0, EDGE_Z0 - t * 0.5), Vector3(w, h, t)], [Vector3(cx, 0, EDGE_Z1 + t * 0.5), Vector3(w, h, t)], [Vector3(EDGE_X0 - t * 0.5, 0, cz), Vector3(t, h, d)], [Vector3(EDGE_X1 + t * 0.5, 0, cz), Vector3(t, h, d)]]:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = spec[1]; cs.shape = bs
		cs.position = spec[0] + Vector3(0, h * 0.5 - 20.0, 0); body.add_child(cs)

var _cat: Array = []
var _trial_i := 0
func _catalog() -> Array:
	if _cat.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/phones_catalog.json"))
		if d is Dictionary: _cat = d.phones
	return _cat
func phone_host_try(ph: Dictionary) -> void:
	var h = get_node_or_null("PhoneHost")
	if h != null: h.try_catalog(ph)

var _sleeping := false
# a random wake-up time in one of three bands: morning (6 to 9), noon (11 to 14) or night (20 to 23)
static func random_wake_hour() -> float:
	var b: int = randi() % 3
	return [randf_range(6.0, 9.0), randf_range(11.0, 14.0), randf_range(20.0, 23.0)][b]
# Sleep (anywhere: HUD Sleep button, or the bed): black screen, the clock jumps to a random wake time (morning, noon or night), then the screen fades back in.
func _sleep() -> void:
	_sleeping = true
	var cl := CanvasLayer.new(); cl.layer = 90; add_child(cl)
	var r := ColorRect.new(); r.color = Color(0, 0, 0, 0); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_STOP; cl.add_child(r)
	var tw := create_tween(); tw.tween_property(r, "color:a", 1.0, 0.8)
	await tw.finished
	if daynight != null: daynight.hour = random_wake_hour()
	await get_tree().create_timer(0.8).timeout
	var tw2 := create_tween(); tw2.tween_property(r, "color:a", 0.0, 1.0)
	await tw2.finished
	cl.queue_free(); _sleeping = false

# Outdoor benches: one Hotaru prop_bench beside each bus stop (sidewalk side, 2.2 m along the stop's x axis), two seats each. The player can Sit on them (sitting works outdoors too).
# Hotaru frontage kit v6 (29 pieces, world coordinates, identity): lamps, trees, planters, benches, bins, flags,
# bollards, portal piers and a sign band on the avenue_1 sidewalk in front of the mall. It replaces the old
# streetlight at x 136 and the zelkova at x 160, both removed from props.json. The kit carries no collision, so each
# piece gets a box; the four benches join the outdoor seat list with the seat points from her table.
func _build_frontage() -> void:
	var ps = load("res://assets/models/mall/facade_kit_v6.glb")
	if ps == null: return
	var n: Node3D = ps.instantiate(); n.name = "Frontage"; add_child(n)
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/frontage_kit.json"))
	if not d is Array: return
	var body := StaticBody3D.new(); body.name = "FrontageBodies"; add_child(body)
	for r in d:
		var piece := String(r["piece"])
		if piece == "portal_sign": continue
		var w := float(r["w"]); var h := float(r["h"]); var dep := float(r["d"])
		if piece == "lamp":                          # collide the post, not the arm over the road
			w = minf(w, 0.72); dep = minf(dep, 0.72)
		elif piece == "tree":
			w = 0.5; dep = 0.5                       # trunk only, the canopy is overhead
		elif piece == "flag":
			w = 0.4; dep = 0.4                       # base only, the banner hangs over the seat line
		var ch: float = minf(h, 1.3)
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
		bx.size = Vector3(w, ch, dep); cs.shape = bx
		cs.position = Vector3(float(r["x"]), float(r["y"]) + ch * 0.5, float(r["z"]))
		body.add_child(cs)
		if piece == "bench":
			for k in ["seat_1", "seat_2"]:
				if r.has(k):
					var sp = r[k]
					outdoor_seats.append(Vector3(float(sp[0]), float(sp[1]), float(sp[2])))

var outdoor_seats: Array = []
func _build_outdoor_benches() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json"))
	if not d is Dictionary: return
	var bs = load("res://assets/models/props/prop_bench.glb")
	if bs == null: return
	var body := StaticBody3D.new(); body.name = "BenchBodies"; add_child(body)
	for r in d.props:
		if String(r[0]) != "prop_bus_stop": continue
		var yaw := deg_to_rad(float(r[4]))
		var basis := Basis(Vector3.UP, yaw)
		var pos := Vector3(float(r[1]), float(r[2]) - 0.35, float(r[3])) + basis * Vector3(2.2, 0, 0)
		var b: Node3D = (bs as PackedScene).instantiate(); b.position = pos; b.basis = basis; add_child(b)
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.75, 0.6, 0.7); cs.shape = bx
		cs.transform = Transform3D(basis, pos + Vector3(0, 0.3, 0)); body.add_child(cs)
		for dx in [-0.45, 0.45]: outdoor_seats.append(pos + basis * Vector3(dx, 0, 0.0))

# Hotaru map icons, one pin per place type. S2 pin = its kiosk entrance (-8.3, 18.5, same spot as rail.gd _kiosk). Door kinds map to an icon; the big far-field buildings are placed by hand. Houses, schools, barber and electronics have no icon yet.
const MAP_ICON := {"cafe": "cafe", "konbini": "kiosk", "inf3_b_blue_kiosk": "kiosk", "inf3_g_yellow_tin_shop": "kiosk", "inf3_d_mint_tin_low": "home", "inf3_a_ochre_two": "home", "inf3_c_pink_tin_two": "home", "inf3_e_cream_three": "home", "inf3_f_grey_unfinished": "home", "inf3_h_teal_three": "home", "inf3_i_brick_row_three": "home", "ramen": "restaurant", "bakery": "bakery", "supermarket": "supermarket", "library": "library", "pharmacy": "pharmacy",
	"boutique": "clothes", "clothing": "clothes", "metro": "station", "home": "home", "bookstore": "bookshop", "phone": "phoneshop",
	"barber": "barber", "electronics": "electronics", "school": "school", "apartment_a": "apartment", "apartment_b": "apartment"}
func _map_markers() -> void:
	for dr in doors:
		var k := String(dr.kind)
		if MAP_ICON.has(k) and k != "school": mapfly.markers.append({"icon": MAP_ICON[k], "p": Vector2(float(dr.p[0]), float(dr.p[2]))})
	# houses of the playable town (house_a, house_b, lane houses) get a home pin at the lot centre
	var m4 = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	for l in m4.lots:
		var nm := String(l.name)
		if nm.begins_with("house_") or nm.begins_with("lane_house"):
			mapfly.markers.append({"icon": "home", "p": Vector2(float(l.cx), float(l.cz))})
	for dr in doors:
		if String(dr.kind) == "school":
			for off in [-2.5, 2.5]: mapfly.markers.append({"icon": "school", "p": Vector2(float(dr.p[0]) + off, float(dr.p[2]))})
	for fx in [["office", 141.0, -124.0], ["hotel", 99.0, -172.0], ["airport", 320.0, 135.0], ["station", -8.3, 18.5]]:
		mapfly.markers.append({"icon": fx[0], "p": Vector2(fx[1], fx[2])})
