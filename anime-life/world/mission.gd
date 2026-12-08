extends Node3D
# ONE MISSION, THE MECHANIC. The cafe owner sends the player to the konbini with something he will not say on the
# phone; the player has three game hours (three real minutes: daynight runs 60 s to the hour) to put it in the right
# pair of hands. Handing it to the wrong shop, or the clock running out, fails it, and a failure is retryable: talk to
# the cafe owner again. Deliberately thin - no city plot, no characters to keep - so it can be thrown away when the
# story is written.
#
# What it needs from the world: a body behind a counter in each shop, which this file puts there itself when the room
# is built. Keepers are the residents' own bodies (character.gd) and their own speech bubble, so nothing new is drawn.

const FONT := "res://assets/fonts/Cairo.ttf"
const BUBBLE_Y := 2.02
# Where each shop's keeper stands. The cafe's counter runs at the door end of the room, so the default spot puts him
# behind it; the konbini's till runs along the back of the shop and its keeper has to stand behind that one instead.
const KEEPER_AT := {"konbini": Vector3(1.2, 0.0, 2.62)}
const TALK_R := 2.6
const FACE_DOT := 0.55
const TALK_CD := 4.0

const START_KIND := "cafe"          # who gives the job
const END_KIND := "konbini"         # who takes it
const DEADLINE_H := 3.0             # game hours, 60 real seconds each
const OWNERS := {"cafe": "res_shopworker", "konbini": "res_olderwoman"}

const L_START_IDLE := "لو حد سأل عن الطلب، أنا مش موجود"
const L_START_GIVE := "خد، قول للراجل بتاع الكونبيني إن الطلب اتأخر، ومتكلّمنيش في التليفون"
const L_START_WAIT := "لسه رايح؟ الطلب مستني"
const L_START_DONE := "وصلت الخبر، تمام. شكرًا"
const L_START_LATE := "خلص الوقت. الراجل قفل خلاص، بلاش تروحله دلوقتي"
const L_END_WRONG := "إيه ده؟ مفيش حاجة ليّا"
const L_END_TAKE := "تمام، قوله إننا استلمنا الخبر. شكرًا"

var m: Node3D                    # main
var state := "idle"              # idle, carrying, delivered, failed
var deadline := 0.0              # DayNight.hour value the job runs out at
const SPEECH := preload("res://world/speech.gd")
var keepers := {}                # kind -> {node, bubble, cd}
var hud: Label

func setup(main: Node3D) -> void:
	m = main
	name = "Mission"
	var pl0 = m.get("player")
	var t = pl0.get("touch") if pl0 != null else null
	if t != null:
		hud = Label.new()
		hud.name = "MissionLine"
		hud.add_theme_font_override("font", load(FONT))
		hud.add_theme_font_size_override("font_size", 22)
		hud.add_theme_color_override("font_color", Color(1, 1, 1))
		hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		hud.add_theme_constant_override("outline_size", 6)
		hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
		hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# A phone has a status bar, and often a camera cutout, across the top of the screen, and the game draws full
		# bleed underneath it. Sit the line below whatever the device says is unusable, and never lower than the
		# 96 px that reads right in a desktop window.
		var top := 96.0
		var safe := DisplayServer.get_display_safe_area()
		var win := DisplayServer.window_get_size()
		if win.y > 0 and safe.size.y > 0:
			var vh := get_viewport().get_visible_rect().size.y
			top = maxf(top, float(safe.position.y) * vh / float(win.y) + 8.0)
		hud.offset_top = top
		hud.offset_left = 0.0
		hud.offset_right = 0.0
		hud.visible = false
		t.add_child(hud)

# A keeper appears in the room when the room is built, and goes away with it. Each one stands behind his own shop's
# counter and faces the customer side: the cafe's counter is at the door end of the room, the konbini's runs along the
# back of the shop, so the spot is per shop (KEEPER_AT).
func on_enter(kind: String, it: Node3D) -> void:
	if not OWNERS.has(kind) or it == null: return
	var ch = load("res://actors/character.gd").new()
	it.add_child(ch)
	if not ch.setup(1.0, String(OWNERS[kind])):
		ch.queue_free(); return
	var sp: Dictionary = m.interior_specs[kind]
	var dx := float(sp.get("door_x", 0.0)); var hz := float(sp.get("hz", 3.0))
	ch.position = KEEPER_AT.get(kind, Vector3(dx - 1.55, 0.0, -hz + 2.35))
	ch.rotation.y = 0.0                       # body front is local -Z: this faces the door
	var lb := Label3D.new(); lb.name = "Say"
	# Facing is set by hand when the line is shown, not by the billboard: see world/speech.gd for the measurement.
	lb.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lb.font = load(FONT); lb.font_size = 64; lb.pixel_size = 0.0012; lb.outline_size = 20
	# Set the direction instead of leaving it to the text server's guess. For pure Arabic this changes nothing - the
	# server already lays the line out right to left, checked against a flat on-screen reference of the same string at
	# the same size. It matters for a line that starts with a digit or a Latin word, which the server would otherwise
	# lay out left to right and drag the Arabic around it with it. Keep it: it is cheap and it is the case that breaks.
	lb.text_direction = TextServer.DIRECTION_RTL
	lb.outline_modulate = Color(0.07, 0.07, 0.09, 0.9)
	lb.position = Vector3(0, BUBBLE_Y, 0)
	lb.visible = false
	ch.add_child(lb)
	keepers[kind] = {"node": ch, "bubble": lb, "cd": 0.0, "armed": true}

func on_exit() -> void:
	keepers.clear()

# A keeper's line is a whole sentence, not the two or three words a pedestrian says, so it is wrapped: one long line
# runs off both edges of a phone screen at reading size.
func _wrap(t: String) -> String:
	var out := PackedStringArray()
	var line := ""
	for w in t.split(" ", false):
		if line.length() > 0 and line.length() + 1 + w.length() > 28:
			out.append(line); line = w
		else:
			line = w if line.length() == 0 else line + " " + w
	out.append(line)
	var r := ""
	for i in out.size():
		r += ("\n" if i > 0 else "") + "\u200F" + out[i]
	return r

func _say(kind: String, text: String) -> void:
	if not keepers.has(kind): return
	var lb: Label3D = keepers[kind]["bubble"]
	if m != null and m.player != null: SPEECH.face(lb, m.player.global_position)
	lb.text = _wrap(text)
	lb.visible = true
	keepers[kind]["cd"] = TALK_CD

func _hour() -> float:
	var dn = m.get_node_or_null("DayNight")
	return float(dn.hour) if dn != null else 0.0

func _player() -> Node3D:
	var p = m.get("player")
	return p if p is Node3D else null

func _process(dt: float) -> void:
	# the countdown, and the clock as the fail condition
	if hud != null:
		if state == "carrying":
			var left: float = maxf(0.0, deadline - _hour())
			hud.visible = true
			hud.text = "الطلب للكونبيني · %d:%02d" % [int(left), int(fmod(left, 1.0) * 60.0)]
			if left <= 0.0: _fail("late")
		else:
			hud.visible = false
	for k in keepers.keys():
		var kp: Dictionary = keepers[k]
		kp.cd = maxf(0.0, float(kp.cd) - dt)
		if float(kp.cd) <= 0.0: (kp.bubble as Label3D).visible = false
		_talk_tick(k, kp)

# Walk up to a keeper and look at them: the job is offered, taken or refused here. Same rule as the residents this
# morning - proximity alone does not do it.
func _talk_tick(kind: String, kp: Dictionary) -> void:
	var pl := _player()
	if pl == null: return
	if float(kp.cd) > 0.0: return
	var ch: Node3D = kp.node
	var d: Vector3 = ch.global_position - pl.global_position
	d.y = 0.0
	# One exchange per visit: the player has to step away before the keeper speaks again. Without this the keeper
	# repeats himself every few seconds while the player stands there, and a failure restarts the job on the spot.
	if d.length() > TALK_R + 0.5:
		kp["armed"] = true
		return
	if d.length() > TALK_R or d.length() < 0.05: return
	if not bool(kp.get("armed", true)): return
	var fwd := Vector3(-sin(pl.yaw), 0.0, -cos(pl.yaw))
	if fwd.dot(d.normalized()) < FACE_DOT: return
	kp["armed"] = false
	if kind == START_KIND: _at_start()
	elif kind == END_KIND: _at_end()

func _at_start() -> void:
	match state:
		"idle":
			_say(START_KIND, L_START_GIVE); state = "carrying"; deadline = _hour() + DEADLINE_H
		"carrying": _say(START_KIND, L_START_WAIT)
		"delivered": _say(START_KIND, L_START_DONE)
		"failed":
			_say(START_KIND, L_START_LATE); state = "idle"     # retryable: the next word starts it again

func _at_end() -> void:
	if state != "carrying":
		_say(END_KIND, L_END_WRONG)
		return
	_say(END_KIND, L_END_TAKE); state = "delivered"

func _fail(_why: String) -> void:
	state = "failed"
	if hud != null: hud.visible = false
