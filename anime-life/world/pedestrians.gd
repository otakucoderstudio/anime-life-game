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
# THE FIVE WALK SPEEDS, one per resident body. Every one of them sits under the clip's own design_speed of 1.477273 m/s
# (read from each GLB's animation extras), so the walk clip always plays at rate 0.76-0.97 and the stride is never
# longer than the frame the garment fixes were tested against - the Student waistband, the ShopWorker apron and the
# Shopper jacket hem all stop being valid above 1.477. The speed comes from the playback rate in character.gd's
# animate(); the hips' translation is never scaled to hit a target speed, because that changes the stride the fixes
# were measured on.
const SPEEDS := [1.12, 1.25, 1.44, 1.18, 1.32]
const TURN := 3.2             # rad/s
const REACH := 0.35           # how close counts as arrived
const CULL := 55.0            # metres from the camera: past this a body is a few pixels, so it stops being drawn and posed
# The crowd is the five resident bodies from batch D: Salaryman, ShopWorker, OlderWoman, Shopper, Student. They are one
# mesh each on a 52-bone rig with their own 1024 CLOTH atlas, so they read as five people rather than five clones; the
# four older street bodies stay in character.gd for the player's fallbacks.
const MODELS := ["res_salaryman", "res_shopworker", "res_olderwoman", "res_shopper", "res_student"]
# [x, z] waypoints along the pavements. Every path runs out and back, so each one turns at both ends.
const PATHS := [
	[[9.6, -6.0], [9.6, -36.0]],
	[[9.6, -44.0], [9.6, -96.0]],
	[[-9.6, -12.0], [-9.6, -60.0]],
	[[-9.6, -66.0], [-9.6, -104.0]],
	[[9.6, -20.0], [9.6, -34.0]],
]
# How many paths are walked at each quality tier when the player has not picked a number himself.
const TIER_COUNT := [1, 2, 4, 5]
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
const PICK_COUNT := [0, 2, 4, 5]

var peds: Array = []          # one dictionary per walking body, in path order

func _ready() -> void:
	Quality.people_changed.connect(_apply)
	_apply()

# The count in force: the player's pick if he has made one, otherwise the quality tier's.
func want() -> int:
	var n: int
	if Quality.people >= 0:
		n = PICK_COUNT[clampi(Quality.people, 0, PICK_COUNT.size() - 1)]
	else:
		n = TIER_COUNT[clampi(Quality.tier, 0, TIER_COUNT.size() - 1)]
	return clampi(n, 0, PATHS.size())

func _apply() -> void:
	var n: int = want()
	# free the bodies past the count: the point of "none" is that they cost nothing, so they must not stay in the tree
	while peds.size() > n:
		var p: Dictionary = peds.pop_back()
		var ch: Node = p.node
		ch.get_parent().remove_child(ch)
		ch.queue_free()
	while peds.size() < n:
		var before := peds.size()
		_spawn(peds.size())
		# a body whose model fails to load must not spin this loop forever
		if peds.size() == before: break
	# a body that was hidden by the distance cull must come back at the right place when it is re-enabled
	for p in peds:
		(p.node as Node3D).visible = true

func _spawn(i: int) -> void:
	var ch = load("res://actors/character.gd").new()
	add_child(ch)
	if not ch.setup(1.0, MODELS[i % MODELS.size()]):
		ch.queue_free()
		return
	var path: Array = PATHS[i]
	var start: Vector3 = _pt(path[0])
	ch.global_position = start
	ch.rotation.y = _face(start, _pt(path[1]))
	peds.append({"node": ch, "path": path, "i": 1, "dir": 1, "speed": float(SPEEDS[i % SPEEDS.size()]), "model": String(MODELS[i % MODELS.size()]), "talk_t": 0.0, "talk_cd": 0.0, "line_i": i % 4, "bubble": null})

func _pt(a: Array) -> Vector3:
	return Vector3(float(a[0]), PAVEMENT_Y, float(a[1]))

# The yaw that makes the BODY face `to`. character.gd puts the model inside a node turned 180 degrees, so a body's
# front is local -Z, not +Z: a body at yaw 0 shows its back to a camera looking down -Z. The bearing to the target
# (atan2(dx, dz)) points the node's +Z at it, which is the body's BACK, so every pedestrian in the street used to walk
# backwards - the four old street bodies and the residents alike. Half a turn is what puts the face on the travel.
func _face(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z) + PI

func _physics_process(dt: float) -> void:
	if peds.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	for p in peds:
		var ch: Node3D = p.node
		var near: bool = cam == null or ch.global_position.distance_to(eye) < CULL
		if ch.visible != near: ch.visible = near
		if not near: continue
		if _talk_tick(p, ch, dt): continue      # stopped and talking: no walking this frame
		if _blocked_by_player(ch): ch.animate(0.0, dt); continue   # he is standing in the way: wait, do not walk into him
		var path: Array = p.path
		var target: Vector3 = _pt(path[int(p.i)])
		var to: Vector3 = target - ch.global_position
		to.y = 0.0
		ch.rotation.y = lerp_angle(ch.rotation.y, _face(Vector3.ZERO, to), clampf(TURN * dt, 0.0, 1.0))
		var step: float = float(p.speed) * dt
		if to.length() <= maxf(step, REACH):
			ch.global_position = target
			p.i = int(p.i) + int(p.dir)
			if int(p.i) >= path.size():
				p.dir = -1
				p.i = path.size() - 2
			elif int(p.i) < 0:
				p.dir = 1
				p.i = 1
		else:
			ch.global_position += to.normalized() * step
		ch.animate(float(p.speed), dt)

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
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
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
	b.visible = true
