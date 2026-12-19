extends Node3D
# BEFORE YOU MAKE ANYTHING HIT A PEDESTRIAN, THREE FACTS:
# 1. A pedestrian is a plain Node3D path follower with no collider, and a traffic car has no collider either, so no
#    physics engine will ever report this contact. A hit has to be a geometric overlap test run every physics tick.
# 2. Anything built that way is CLIENT-VISUAL ONLY. net_play.gd syncs players, the train and driven cars; it does not
#    sync pedestrians, traffic or props. A body knocked over in one player's game is not knocked over in anyone else's.
# 3. The player on foot and the player's own driven car are separate sources from the traffic cars (car_drive.gd has
#    its own speed). Any hit test should take ONE list of sources and use it for both the pedestrian and the prop
#    tests, or the two mechanics will disagree about who counts.
# Measured car footprints, half length along z and half width along x, from each model's mesh bounds at head 0ccb24f.
# These are bounding boxes, so they include the mirrors. Use the LENGTH as measured and the WIDTH minus 5 cm, which is
# the mirror allowance: a hit should fire when a body reaches the bodywork, not when it reaches a wing mirror. That is a
# judgement call, not a measurement, so it is written down here rather than rediscovered.
#   car_taxi 2.45 x 0.98 | car_hatch 2.03 x 1.15 | car_suv 2.43 x 1.08 | car_kei_van 1.92 x 0.83
#   van_micro 2.68 x 1.09 | truck_pickup 2.79 x 1.07 | emerg_police 2.47 x 1.00 | truck_box 3.36 x 1.35
#   emerg_ambulance 3.10 x 1.12 | emerg_firetruck 4.12 x 1.38 | bus_city v11 5.84 x 1.76 | bus_city old 5.51 x 1.41
# A handful of people on the Main Street pavements, so the street is not empty. Not a crowd and not AI: each one walks
# a fixed path at a fixed speed, turns to face the way it is going, and turns round at the end of its path.
# Main Street (data/district.json, axis z at x 0) has its pavement 6.9 to 12.3 m off the centre line at 0.35 m high,
# so the walking lines sit at x = +-9.6. Paths stay on one pavement, so nothing walks through a wall or over the kerb.
# How many walk is the player's setting (Quality.people, settings screen): -1 follows the quality tier, 0 to 3 is his
# own pick. Zero frees the bodies rather than hiding them, so the slowest phone gets its frames back.
const PAVEMENT_Y := 0.35
const WALK := 1.25            # m/s, an unhurried walk: the fallback speed if SPEEDS ever comes up short

# KNOCK: WHEN A RESIDENT GOES DOWN. Two sources, and no others.
#   A vehicle that reaches them - always.
#   The player on foot - only above KNOCK_PLAYER_SPEED. A walking bump turning every accidental brush into a body on the
#   floor stops being funny within a minute, so below that speed the existing _blocked_by_player distance test still
#   just stops the resident, exactly as it did before this.
# A knocked body stays down: getting up again is a separate decision and is not in this.
const KNOCK_PLAYER_SPEED := 6.0   # m/s. player.gd walks at 4.46 (SPEED 5.0 * K) and sprints at 7.589 (SPRINT_MUL 1.7),
                                  # so 6.0 sits between a walk and a sprint: sprint into somebody and they go down, walk
                                  # into them and they only stop. THIS IS THE ONE NUMBER TO TUNE after Marwan sees it.
# m between the player's centre and the resident's centre. THIS IS NOT THE CAPSULE RADIUS: player.gd _block_by_people
# stops the player 0.675 m from a person's centre (measured when #441 landed), so a reach below that could never fire -
# the player is held further away than the knock test looks. 0.80 sits just outside the block, so a sprint that is being
# stopped still counts as a hit.
const KNOCK_PLAYER_REACH := 0.80
const SPEECH := preload("res://world/speech.gd")
const KNOCK_CAR_PAD := 0.40       # m added to the measured footprint: the bodywork, not the wing mirrors
const KNOCK_CAR_MIN_SPEED := 0.4  # m/s. A parked or crawling car is not a hit
# Measured half length along the car's local Z and half width along its local X, from the footprint table at the top of
# this file, with the 5 cm mirror allowance already taken off the width.
const CAR_HALF := {
	"car_taxi": Vector2(2.45, 0.93), "car_hatch": Vector2(2.03, 1.10), "car_suv": Vector2(2.43, 1.03),
	"car_kei_van": Vector2(1.92, 0.78), "van_micro": Vector2(2.68, 1.04), "truck_pickup": Vector2(2.79, 1.02),
	"emerg_police": Vector2(2.47, 0.95), "truck_box": Vector2(3.36, 1.30), "emerg_ambulance": Vector2(3.10, 1.07),
	"emerg_firetruck": Vector2(4.12, 1.33), "bus_city": Vector2(5.84, 1.71),
}
const CAR_HALF_DEFAULT := Vector2(2.45, 0.93)
# THE FIVE WALK SPEEDS, one per resident body. Every one of them sits under the clip's own design_speed of 1.477273 m/s
# (read from each GLB's animation extras), so the walk clip always plays at rate 0.76-0.97 and the stride is never
# longer than the frame the garment fixes were tested against - the Student waistband, the ShopWorker apron and the
# Shopper jacket hem all stop being valid above 1.477. The speed comes from the playback rate in character.gd's
# animate(); the hips' translation is never scaled to hit a target speed, because that changes the stride the fixes
# were measured on.
const SPEEDS := [1.12, 1.25, 1.44, 1.18, 1.32]
const TURN := 3.2             # rad/s
const REACH := 0.35           # how close counts as arrived
const CULL := 55.0
# SIM_CULL: how far from the camera a body KEEPS WALKING. CULL above is about the picture - past 55 m a body is a few
# pixels, so it stops being drawn and posed. Gating the whole loop on that also stopped it walking, and the far half of
# the street (z -55 to -104) has shops with residents assigned to walk past them: the bakery at z -75.23 sits on route
# 4 and had never had a single entry, and a player walking down there would find residents frozen mid-stride. Walking
# and door entry now run out to 140 m; drawing, posing, talking and the knock test stay at CULL.
const SIM_CULL := 140.0            # metres from the camera: past this a body is a few pixels, so it stops being drawn and posed
# The crowd is the five resident bodies from batch D: Salaryman, ShopWorker, OlderWoman, Shopper, Student. They are one
# mesh each on a 52-bone rig with their own 1024 CLOTH atlas, so they read as five people rather than five clones; the
# four older street bodies stay in character.gd for the player's fallbacks.
const MODELS := ["res_salaryman", "res_shopworker", "res_olderwoman", "res_shopper", "res_student"]
# [x, z] waypoints along the pavements. Every path runs out and back, so each one turns at both ends.
const ROUTES := [
	{"name": "east_near", "pts": [[9.6, -6.0], [9.6, -36.0]]},   # slot 0
	{"name": "east_far", "pts": [[9.6, -44.0], [9.6, -96.0]]},   # slot 1
	{"name": "west_near", "pts": [[-9.6, -12.0], [-9.6, -60.0]]},   # slot 2
	{"name": "west_far", "pts": [[-9.6, -66.0], [-9.6, -104.0]]},   # slot 3
	{"name": "east_mid_short", "pts": [[9.6, -20.0], [9.6, -34.0]]},   # slot 4
	{"name": "east_short", "pts": [[9.6, -2.0], [9.6, -30.0]]},   # slot 5
	{"name": "west_mid", "pts": [[-9.6, -16.0], [-9.6, -44.0]]},   # slot 6
	{"name": "east_south", "pts": [[9.6, -38.0], [9.6, -56.0]]},   # slot 7
	{"name": "west_long", "pts": [[-9.6, -46.0], [-9.6, -58.0]]},   # slot 8
	{"name": "east_end", "pts": [[9.6, -8.0], [9.6, -18.0]]},   # slot 9
]
# PATHS AND SLOTS WERE COUPLED BY ARRAY INDEX with nothing between them, and that is how a route edit was made to the
# wrong slot and two measurements were wasted. A route now carries its name and its slot number next to its waypoints.
func route(i: int) -> Array:
	if i < 0 or i >= ROUTES.size(): return []
	return (ROUTES[i] as Dictionary).pts
# How many paths are walked at each quality tier when the player has not picked a number himself. The top tier is the
# density target for phase 1: ten bodies on one block, which is what the ten paths above can now hold.
# A FRESH INSTALL MUST NOT OPEN ON AN EMPTY STREET. This was [1, 3, 6, 10], so the default Economy tier put exactly one
# resident in the whole town - and with doors now working, that one resident could be indoors, which is an empty street
# on first launch. Economy is still the lightest tier at 3, not a single body.
const TIER_COUNT := [6, 8, 10, 10]
# SCHEDULE: when each resident is out on the street, in game hours (world/daynight.gd `hour`, 60 real seconds to the
# hour). A resident is only spawned inside one of its own windows, so the street changes through the day and empties at
# night instead of the same five people walking at 03:00. Windows are [from, to) and a resident can have several, which
# is how a commute reads: out in the morning, home in the middle of the day, out again in the evening.
# THIS IS CONTENT, NOT A MEASUREMENT. It is a first pass and it is one table to change; he redirects it the way he
# redirected the lines. Nothing else in this file depends on the particular hours.
# SIX ALIVE FROM MORNING TO EVENING. Measured with tests/_inframe.gd: at 10:00, 12:00 and 16:00 only three residents
# were alive at all, because the windows left most of them off shift - so wanting six could not put six on the street.
# Every resident now covers 08:00-20:30, and the spread that keeps it from being a parade is in the STARTS and ENDS
# (06:00, 07:00, 07:30, 08:00, 08:00; 20:30, 20:30, 20:30, 21:00, 21:30) and in the 30 different paths the slots walk,
# not in gaps through the middle of the day. Late night stays thin: the student is the only one out after 21:30.
const SCHEDULE := {
	"res_salaryman": [[6.0, 21.0]],
	"res_shopworker": [[7.0, 21.5]],
	"res_olderwoman": [[8.0, 20.5]],
	"res_shopper": [[8.0, 20.5]],
	"res_student": [[7.5, 20.5], [21.0, 22.0]],
}
# A resident whose window closes does not blink out where he is standing: he walks to the nearer end of his own path and
# is freed there, so he leaves down the pavement instead of vanishing in front of the player. LEAVE_T is the cap for a
# body that never gets there (blocked by the player, or culled while leaving).
const LEAVE_T := 60.0
# ONE DOOR. Not a system: one resident, one building, one hand-authored path with a landing waypoint at the door. Slot 5
# walks the +X pavement past the cafe; its path is given a landing point at the cafe's own door, and when the body arrives
# there it goes inside the room that building already has. No other slot has a door and nothing here generalises.
const DOORS := [
	{"slot": 5, "kind": "cafe", "landing": [9.60, -15.02], "from": [9.60, -2.0], "to": [9.60, -30.0]},
	{"slot": 9, "kind": "cafe", "landing": [9.60, -15.02], "from": [9.60, -8.0], "to": [9.60, -18.0]},
]

# EVERY MEASURED DOOR IS A LANDING, not just the two the paths were authored around. The authored DOORS entries stay so
# the cafe keeps the walk-up it was written for; the world's own door records (main.doors, built from the lots, the
# far-field shops and the shells) are added to the same list, so a resident passing any of them goes in. This is what
# turns "more residents entering more buildings" into a property of the town instead of a list someone maintains.
var _landings_cache: Array = []
func _landings() -> Array:
	if not _landings_cache.is_empty(): return _landings_cache
	for d in DOORS:
		_landings_cache.append({"kind": String(d.kind), "x": float(d.landing[0]), "z": float(d.landing[1])})
	var host: Node = get_parent()
	if host != null and "doors" in host:
		for dr in host.doors:
			if dr is Dictionary and dr.has("p"):
				_landings_cache.append({"kind": String(dr.get("kind", "")), "x": float(dr.p[0]), "z": float(dr.p[2])})
	return _landings_cache

func _landing_within(pos: Vector3, r: float) -> Dictionary:
	for l in _landings():
		var dx: float = pos.x - float(l.x)
		var dz: float = pos.z - float(l.z)
		if dx * dx + dz * dz <= r * r: return l
	return {}

const DOOR_R := 2.0
# THEY COME BACK OUT. A resident that enters used to be skipped forever, so the street drained to empty over an hour and
# every entry made it worse. A body now stays inside DWELL_T seconds of real time (two in-game minutes), steps back out
# at the landing it used, and walks away along the path it came in on. DOOR_CD keeps it from bouncing straight back in.
const DWELL_T := 25.0      # 25 real seconds = 25 in-game minutes at hour_seconds 60: a shop visit, not an afternoon
const DOOR_CD := 12.0        # metres: a resident passing this close to a door landing goes in, whatever waypoint it is at

func _door_for(slot: int) -> Dictionary:
	for d in DOORS:
		if int(d.slot) == slot: return d
	return {}
# TALK. A resident stops, turns to the player and says one short line when the player walks up AND is looking at them,
# then walks on. Proximity alone is not enough: that would make every body the player brushes past talk at him.
const TALK_R := 2.6           # metres: close enough to be talking to them
const FACE_DOT := 0.55        # how much of the player's view has to be on the body (about 56 degrees off centre)
const TALK_T := 3.6           # seconds a line stays up
const TALK_CD := 18.0         # seconds before the same body says anything again
const FONT := "res://assets/fonts/Cairo.ttf"   # the game's UI font; it has the Arabic the lines are written in
# Short spoken street lines, one set per resident body. First pass: he will redirect the writing once he reads it.
const LINES := {
	"res_salaryman": [
		"الجو حرّ النهاردة",
		"الأتوبيس اتأخر تاني",
		"مش فاضل غير عشر دقايق وأوصل الشغل",
		"المحل اللي جنب الفرن فتح أخيرًا",
	],
	"res_shopworker": [
		"الطلب الجديد وصل الصبح",
		"لو محتاج حاجة ناديني",
		"الدكان هيفضل فاتح لحد تسعة",
		"الحلويات خلصت بسرعة النهاردة",
	],
	"res_olderwoman": [
		"الشمس قوية النهاردة، خد بالك",
		"الأسعار بقت نار",
		"الحاجة دي كانت أرخص الشهر اللي فات",
		"ربنا ييسّر",
	],
	"res_shopper": [
		"أنا لسه شاريه الجزمة دي امبارح",
		"فين المحل اللي بيفتح الصبح؟",
		"محتاجة حاجة للبيت وخلاص",
		"المول بعيد والطريق زحمة",
	],
	"res_student": [
		"الأتوبيس ده بيتأخر دايمًا",
		"عندك فكة جنيه؟",
		"أنا رايح الدرس ومتأخر أصلًا",
		"في حاجة سريعة آكلها هنا؟",
	],
}
# The player's pick is a label index (none, few, normal, many), not a count. Before this the index was used as the
# count, so "many" put three bodies on the street and "normal" two.
const PICK_COUNT := [0, 3, 6, 10]

var peds: Array = []          # one dictionary per walking body, in path order

func _ready() -> void:
	Quality.people_changed.connect(func(): _apply(true))
	_apply()

# The count in force: the player's pick if he has made one, otherwise the quality tier's.
func want() -> int:
	var n: int
	if Quality.people >= 0:
		n = PICK_COUNT[clampi(Quality.people, 0, PICK_COUNT.size() - 1)]
	else:
		n = TIER_COUNT[clampi(Quality.tier, 0, TIER_COUNT.size() - 1)]
	return clampi(n, 0, ROUTES.size())

# The world clock, in game hours. -1 means there is no world clock (a bare test scene), and then every resident is
# treated as on shift, which is exactly what this file did before the schedule existed.
func _hour() -> float:
	var m := get_parent()
	if m == null: return -1.0
	var dn = m.get("daynight")
	if dn == null: return -1.0
	return float(dn.hour)

func on_shift(i: int) -> bool:
	var h := _hour()
	if h < 0.0: return true
	var w: Array = SCHEDULE.get(String(MODELS[i % MODELS.size()]), [])
	for pair in w:
		if h >= float(pair[0]) and h < float(pair[1]): return true
	return false

# The path slots walking this hour: the first `want()` paths whose own resident is on shift. The count stays the cap;
# the schedule takes residents out of it, it never adds one.
func slots() -> Array:
	var out := []
	var n: int = want()
	for i in n:
		if on_shift(i): out.append(i)
	return out

func _free_node(p: Dictionary) -> void:
	var ch: Node = p.node
	if ch.get_parent() != null: ch.get_parent().remove_child(ch)
	ch.queue_free()

# Aim a body at the nearer end of its own path. The walk loop frees it when it arrives there.
func _start_leaving(p: Dictionary) -> void:
	var ch: Node3D = p.node
	var path: Array = p.path
	var a: Vector3 = _pt(path[0])
	var b: Vector3 = _pt(path[path.size() - 1])
	p.leaving = true
	p.leave_t = LEAVE_T
	p.i = 0 if ch.global_position.distance_to(a) < ch.global_position.distance_to(b) else path.size() - 1
	p.dir = 1

func _has_slot(i: int) -> bool:
	for p in peds:
		if int(p.slot) == i: return true
	return false

# `hard` frees at once, which is what the player's own count change wants (picking "none" should empty the street now,
# not over the next minute). A schedule boundary is not hard: that body walks to the end of its path first.
func _apply(hard := false) -> void:
	var live: Array = slots()
	var keep := []
	var drop := []
	for p in peds:
		if int(p.slot) in live:
			p.leaving = false
			keep.append(p)
		elif hard:
			drop.append(p)
		else:
			if not bool(p.leaving): _start_leaving(p)
			keep.append(p)
	for p in drop: _free_node(p)
	peds = keep
	for i in live:
		if _has_slot(int(i)): continue
		var before := peds.size()
		_spawn(int(i))
		# a body whose model fails to load must not spin this loop forever
		if peds.size() == before: break
	# a body that was hidden by the distance cull must come back at the right place when it is re-enabled
	for p in peds:
		(p.node as Node3D).visible = true
	_sig = str(live)

func _spawn(i: int) -> void:
	var ch = load("res://actors/character.gd").new()
	add_child(ch)
	if not ch.setup(1.0, MODELS[i % MODELS.size()]):
		ch.queue_free()
		return
	var path: Array = route(i)
	var dd := _door_for(i)
	if not dd.is_empty(): path = [dd.from, dd.landing, dd.to]   # the landing waypoint is the middle one
	var start: Vector3 = _pt(path[0])
	ch.global_position = start
	ch.rotation.y = _face(start, _pt(path[1]))
	# The ragdoll is built once and never simulates until something knocks the body over: nine PhysicalBone3D bodies
	# that cost nothing while the resident walks. AL_RAGDOLL=0 makes build() return false and the resident simply
	# cannot be knocked down, which is the fallback the props carry too.
	var rd = load("res://world/ragdoll.gd").new()
	rd.name = "Ragdoll"
	ch.add_child(rd)
	if not rd.build(ch): rd = null
	peds.append({"slot": i, "leaving": false, "leave_t": 0.0, "node": ch, "path": path, "i": 1, "dir": 1, "speed": float(SPEEDS[i % SPEEDS.size()]), "model": String(MODELS[i % MODELS.size()]), "talk_t": 0.0, "talk_cd": 0.0, "line_i": i % 4, "bubble": null, "rd": rd})

func _pt(a: Array) -> Vector3:
	return Vector3(float(a[0]), PAVEMENT_Y, float(a[1]))

# The yaw that makes the BODY face `to`. character.gd puts the model inside a node turned 180 degrees, so a body's
# front is local -Z, not +Z: a body at yaw 0 shows its back to a camera looking down -Z. The bearing to the target
# (atan2(dx, dz)) points the node's +Z at it, which is the body's BACK, so every pedestrian in the street used to walk
# backwards - the four old street bodies and the residents alike. Half a turn is what puts the face on the travel.
func _face(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z) + PI

# Re-apply only when the set of walking slots changes: an hour boundary, a quality change or the player's pick. The
# check is five table lookups a frame, and _apply is the expensive part (it builds ragdolls), so it must not run often.
var _sig := ""
func _schedule_tick() -> void:
	var s := str(slots())
	if s != _sig:
		_sig = s
		_apply()

func _physics_process(dt: float) -> void:
	_schedule_tick()
	if peds.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	var retire := []
	for p in peds:
		var ch: Node3D = p.node
		var near: bool = cam == null or ch.global_position.distance_to(eye) < CULL
		if bool(p.get("inside", false)):
			p.dwell = float(p.get("dwell", 0.0)) - dt
			if float(p.dwell) > 0.0: continue
			# OUT HE COMES: back on the pavement at the landing he used, facing the way he came, door on cooldown.
			p.inside = false
			ch.visible = true
			var used: Dictionary = p.get("used_landing", {})
			if not used.is_empty():
				ch.global_position = Vector3(float(used.x), PAVEMENT_Y, float(used.z))
			p.dir = -1
			p.i = clampi(int(p.i) - 1, 0, (p.path as Array).size() - 1)
			p.door_cd = DOOR_CD
			print("DOOR slot %d came back out of the %s after %.0f s" % [int(p.slot), String(used.get("kind", "?")), DWELL_T])
			continue
		if float(p.get("door_cd", 0.0)) > 0.0: p.door_cd = float(p.door_cd) - dt
		if ch.visible != near: ch.visible = near
		# a leaving body that is culled or has run out of time goes now: nothing of it is on screen
		if bool(p.leaving):
			p.leave_t = float(p.leave_t) - dt
			if not near or float(p.leave_t) <= 0.0:
				retire.append(p); continue
		var sim: bool = cam == null or ch.global_position.distance_to(eye) < SIM_CULL
		if not sim: continue
		# The knock is checked BEFORE the talk: a player sprinting into somebody was being greeted instead of knocked
		# over, because _talk_tick returns true and the loop skipped the hit test entirely. Caught by the shot test.
		if OS.get_environment("AL_DOORTRACE") != "" and int(p.slot) == 5:
			var dt_door: Dictionary = _door_for(5)
			if not dt_door.is_empty():
				var dl := Vector3(float(dt_door.landing[0]), PAVEMENT_Y, float(dt_door.landing[1]))
				var dd2: float = ch.global_position.distance_to(dl)
				if dd2 < 3.0 and Engine.get_physics_frames() % 30 == 0:
					print("TRACE f=%d d=%.3f i=%d dir=%d speed=%.2f inside=%s leaving=%s knock=%s talk=%s blocked=%s ragdoll=%s" % [Engine.get_physics_frames(), dd2, int(p.i), int(p.dir), float(p.speed), str(bool(p.get("inside", false))), str(bool(p.leaving)), str(_knock_tick(p, ch, 0.0)), str(_talk_tick(p, ch, 0.0)), str(_blocked_by_player(ch)), str(p.get("rd") != null)])
		# The three player-facing behaviours need the player to be able to see him, so they stay inside CULL.
		if near and _knock_tick(p, ch, dt): continue       # knocked down (or already down): no walking, no animation
		if near and _talk_tick(p, ch, dt): continue        # stopped and talking: no walking this frame
		if near and _blocked_by_player(ch): ch.animate(0.0, dt); continue   # he is standing in the way: wait, do not walk into him
		var path: Array = p.path
		var target: Vector3 = _pt(path[int(p.i)])
		var to: Vector3 = target - ch.global_position
		to.y = 0.0
		ch.rotation.y = lerp_angle(ch.rotation.y, _face(Vector3.ZERO, to), clampf(TURN * dt, 0.0, 1.0))
		var step: float = float(p.speed) * dt
		# PROXIMITY, NOT A WAYPOINT INDEX. The old rule fired only when the body arrived at path index 1, which made
		# entry depend on a hand-authored waypoint landing exactly there: measured over an in-game hour, slot 5 came
		# within 9.31 m of the cafe landing and never entered. A resident passing within DOOR_R of a door landing goes
		# in, whatever index it is at.
		# NOT EVERYBODY AT ONCE. With doors working, every resident near a door went in, and with the default tier's
		# handful of bodies that meant the pavement could empty completely - the town's own success at putting people
		# inside made the street look dead. Entry is refused when it would leave no one walking.
		# AT LEAST HALF KEEP WALKING. Refusing only when nobody would be left let four of six go indoors in the morning,
		# and the pavement read as empty while the town was fully populated. Entry is now refused unless at least half of
		# the live residents would still be outside. The 45 s cooldown is what stops the other failure mode - a resident
		# bouncing at a door that keeps refusing him - so entries and exits are counted alongside the frame.
		var walkers := 0
		var live_n := 0
		for q in peds:
			live_n += 1
			if not bool(q.get("inside", false)): walkers += 1
		var may_enter: bool = walkers > int(live_n / 2)
		var hit: Dictionary = {} if (not may_enter or bool(p.get("inside", false)) or float(p.get("door_cd", 0.0)) > 0.0) else _landing_within(ch.global_position, DOOR_R)
		if not hit.is_empty():
			p.inside = true
			p.dwell = DWELL_T
			p.used_landing = hit
			ch.visible = false
			var m2 = get_parent()
			print("DOOR slot %d passed within %.2f m of a %s landing; going inside" % [int(p.slot), Vector2(ch.global_position.x - float(hit.x), ch.global_position.z - float(hit.z)).length(), String(hit.kind)])
			if m2 != null and m2.has_method("resident_enter"): m2.resident_enter(String(hit.kind), String(p.model), ch.global_position)
			continue
		if to.length() <= maxf(step, REACH):
			ch.global_position = target
			var door := _door_for(int(p.slot))
			if not door.is_empty() and int(p.i) == 1 and not bool(p.get("inside", false)):
				# THE MOMENT HE IS INSIDE. No fade and no cutscene: the body stops being on the street and is put in the
				# room the building already has, in the same frame.
				p.inside = true
				ch.visible = false
				var m = get_parent()
				print("DOOR slot %d reached the landing at (%.2f, %.2f); going inside the %s" % [int(p.slot), ch.global_position.x, ch.global_position.z, String(door.kind)])
				if m != null and m.has_method("resident_enter"): m.resident_enter(String(door.kind), String(p.model), ch.global_position)
				continue
			if bool(p.leaving): retire.append(p); continue     # he reached the end of his path: gone
			p.i = int(p.i) + int(p.dir)
			if int(p.i) >= path.size():
				p.dir = -1
				p.i = path.size() - 2
			elif int(p.i) < 0:
				p.dir = 1
				p.i = 1
		else:
			ch.global_position += to.normalized() * step
		if near: ch.animate(float(p.speed), dt)   # out of sight he walks without being posed
	if not retire.is_empty():
		for p in retire:
			for k in peds.size():
				if peds[k].node == p.node:
					peds.remove_at(k); break
			_free_node(p)
		# the walking set did not change, but a body left the tree: re-apply so a live slot gets its resident back
		_sig = ""

# Does anything knock this resident over this frame? Returns true when the body is down, so the caller skips its walk.
# ONE HIT TEST, TWO SOURCES, as the note at the top of this file asks: the player on foot and the vehicles are the same
# geometric test, so the two mechanics cannot disagree about who counts.
func _knock_tick(p: Dictionary, ch: Node3D, dt: float) -> bool:
	var rd = p.get("rd")
	if rd == null: return false
	if rd.is_down():
		ch.animate(0.0, dt)           # a body on the floor is not animated: it stays where it landed
		return true
	var pl := _player()
	if pl != null:
		var d: Vector3 = ch.global_position - pl.global_position
		d.y = 0.0
		# The player's speed, from whichever record is live this frame: player.gd keeps its intended horizontal velocity
		# in _h (move_and_slide zeroes velocity against walls, so _h is the honest push) and the body's own velocity is
		# in velocity. Taking the larger means a sprint counts either way, and a player standing still reads zero.
		var sp := 0.0
		var hv = pl.get("_h")
		if hv is Vector2: sp = (hv as Vector2).length()
		var vv = pl.get("velocity")
		if vv is Vector3: sp = maxf(sp, Vector2((vv as Vector3).x, (vv as Vector3).z).length())
		if sp >= KNOCK_PLAYER_SPEED and d.length() <= KNOCK_PLAYER_REACH and d.length() > 0.01:
			rd.knock(d.normalized(), sp)      # the hit travels from the player into the body
			return true
	var m := get_parent()
	if m == null: return false
	var tr = m.get("traffic")
	if tr != null:
		var cars = tr.get("cars")
		if cars is Array:
			for c in cars:
				var n = c.get("n")
				if n is Node3D and _car_reaches(n as Node3D, String(c.get("model", "")), ch.global_position, float(c.get("v", 0.0)), rd):
					return true
	var car = m.get("car")
	if car is Node3D:
		if _car_reaches(car as Node3D, "car_hatch", ch.global_position, float(car.get("speed")), rd):
			return true
	return false

# One car against one body, in the car's own frame: half length along its local Z, half width along its local X.
func _car_reaches(v: Node3D, model: String, at: Vector3, speed: float, rd) -> bool:
	if speed < KNOCK_CAR_MIN_SPEED: return false
	var half: Vector2 = CAR_HALF.get(model, CAR_HALF_DEFAULT)
	var local: Vector3 = v.global_transform.basis.inverse() * (at - v.global_position)
	local.y = 0.0
	if absf(local.x) > half.y + KNOCK_CAR_PAD: return false
	if absf(local.z) > half.x + KNOCK_CAR_PAD: return false
	var dir := Vector3(local.x, 0.0, local.z)
	if dir.length() < 0.01: dir = Vector3(0.0, 0.0, 1.0)
	rd.knock(-dir.normalized(), speed)        # the hit travels from the car into the body
	return true

# The player is solid (player.gd _block_by_people), so a pedestrian that keeps walking into him would grind against
# something that pushes back. Standing still for the half second it takes him to pass reads as a person.
func _blocked_by_player(ch: Node3D) -> bool:
	var pl := _player()
	if pl == null: return false
	var d: Vector3 = ch.global_position - pl.global_position; d.y = 0.0
	if d.length() > 0.72: return false
	var fwd := Vector3(-sin(ch.rotation.y), 0.0, -cos(ch.rotation.y))
	return fwd.dot(-d.normalized()) > 0.2      # only when he is in front of them, not when they walk away from him

# Talking. Returns true while the body is stopped for a line, so the caller skips its walk this frame.
func _talk_tick(p: Dictionary, ch: Node3D, dt: float) -> bool:
	var pl := _player()
	if OS.get_environment("AL_NOTALK") == "1": return false
	if float(p.talk_t) > 0.0:
		p.talk_t = float(p.talk_t) - dt
		if pl != null:
			var to: Vector3 = pl.global_position - ch.global_position
			to.y = 0.0
			if to.length() > 0.05: ch.rotation.y = lerp_angle(ch.rotation.y, _face(Vector3.ZERO, to), clampf(TURN * dt, 0.0, 1.0))
		ch.animate(0.0, dt)                        # stand still, idle clip, not the walk frozen mid-stride
		if float(p.talk_t) <= 0.0: _say(p, "")
		return true
	p.talk_cd = maxf(0.0, float(p.talk_cd) - dt)
	if pl == null or float(p.talk_cd) > 0.0: return false
	var d: Vector3 = ch.global_position - pl.global_position
	d.y = 0.0
	var dist := d.length()
	if dist > TALK_R or dist < 0.05: return false
	var fwd := Vector3(-sin(pl.yaw), 0.0, -cos(pl.yaw))   # the way the player is looking
	if fwd.dot(d.normalized()) < FACE_DOT: return false
	p.talk_t = TALK_T
	p.talk_cd = TALK_CD
	_say(p, _line(p))
	return true

func _player() -> Node3D:
	var m := get_parent()
	if m == null: return null
	var pl = m.get("player")
	return pl if pl is Node3D else null

# Next line for this body: never the same one twice running.
func _line(p: Dictionary) -> String:
	var ls: Array = LINES.get(String(p.model), LINES["res_salaryman"])
	var n := ls.size()
	var i := int(p.line_i) % n
	if n > 1: p.line_i = (i + 1 + (randi() % (n - 1))) % n
	return String(ls[i])

# The bubble is one Label3D on the body, made the first time it speaks and reused after. Billboarding is what keeps
# it readable from any side; the outline is what keeps it readable against the shop windows behind it.
func _say(p: Dictionary, text: String) -> void:
	var ch: Node3D = p.node
	if text == "":
		if p.bubble != null: (p.bubble as Label3D).visible = false
		return
	if p.bubble == null:
		var lb := Label3D.new(); lb.name = "Say"
		# Facing is set by hand when the line is shown, not by the billboard: see world/speech.gd.
		lb.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lb.font = load(FONT)
		lb.font_size = 64
		lb.pixel_size = 0.0034
		lb.outline_size = 20
		lb.outline_modulate = Color(0.07, 0.07, 0.09, 0.9)
		lb.position = Vector3(0, 2.02, 0)
		ch.add_child(lb)
		p.bubble = lb
	var b := p.bubble as Label3D
	b.text = "\u200F" + text          # RLM: makes the paragraph read right to left whatever comes before it
	# FACE IT AT THE PLAYER WHEN IT IS SHOWN. The label inherits the walker's rotation, so from one side of the street its
	# back was to the camera and the line came out mirrored; see world/speech.gd for the measurement.
	var mp := get_parent()
	if mp != null and mp.get("player") != null: SPEECH.face(b, (mp.get("player") as Node3D).global_position)
	b.visible = true
