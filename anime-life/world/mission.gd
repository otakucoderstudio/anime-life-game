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
const BUBBLE_Y := 1.88   # a keeper's line hangs above his head, clear of the job line at the top of the screen
# Where each shop's keeper stands. The cafe's counter runs at the door end of the room, so the default spot puts him
# behind it; the konbini's till runs along the back of the shop and its keeper has to stand behind that one instead.
const KEEPER_AT := {"konbini": Vector3(1.2, 0.0, 2.62), "phone": Vector3(-0.2, 0.0, -1.4)}
const TALK_R := 2.6
const FACE_DOT := 0.55
const TALK_CD := 4.0

const START_KIND := "cafe"          # who gives the job
const END_KIND := "konbini"         # who takes it
const SHOP_KIND := "phone"          # the phone shop, where the money goes
const DEADLINE_H := 3.0             # game hours, 60 real seconds each
const OWNERS := {"cafe": "res_shopworker", "konbini": "res_olderwoman", "phone": "res_salaryman"}

const L_START_IDLE := "لو حد سأل عن الطلب، أنا مش موجود"
const L_START_GIVE := "خد، قول للراجل بتاع الكونبيني إن الطلب اتأخر، ومتكلّمنيش في التليفون"
const L_START_WAIT := "لسه رايح؟ الطلب مستني"
const L_START_DONE := "وصلت الخبر، تمام. شكرًا"
const L_START_LATE := "خلص الوقت. الراجل قفل خلاص، بلاش تروحله دلوقتي"
const L_END_WRONG := "إيه ده؟ مفيش حاجة ليّا"
const L_END_TAKE := "تمام، قوله إننا استلمنا الخبر. شكرًا"
# Said on the job line, not by a keeper: the player who runs out of time is usually standing in the konbini, and the only
# keeper who could tell them is behind the counter in the cafe.
const L_LATE_HUD := "خلص الوقت · ارجع للكافيه"
# The phone shop's clerk. He says the same thing every time; what changes is the line the notice adds, once, when the phone in
# the player's pocket is new to him.
const L_SHOP := "جرّب اللي على الستاند، ولو عجبك خده"
# PEOPLE NOTICE THE PHONE. It is the only thing money buys in this game and until now nothing in the world had ever looked at
# it. These are said once by each keeper the first time they speak to the player after an upgrade, appended to whatever they
# were already saying: dialogue, not a system, and no new interface.
const NOTICE := {
	1: "جبت تليفون، تمام",
	2: "التليفون ده غالي",
	3: "ده مش تليفون عادي",
}
# WHAT COUNTS AS EXPENSIVE, in the only currency this game has: deliveries. 25 and 80 are design's own upgrade rungs, and at
# 725 a delivery they are 18,125 and 58,000 - the same three numbers the catalogue's ladder was already sitting on.
const PHONE_TIER_1 := 18125
const PHONE_TIER_2 := 58000
# The loop is repeatable: the cafe keeps handing out work, so a second delivery is possible without a new save.
const L_START_AGAIN := "في طلب تاني، خده وروح للكونبيني"
const NOTE_S := 4.0               # how long a line stays on the job line

var m: Node3D                    # main
var state := "idle"              # idle, carrying, delivered, failed
var deadline := 0.0              # DayNight.hour value the job runs out at
const SPEECH := preload("res://world/speech.gd")
var keepers := {}                # kind -> {node, bubble, cd}
# THE WALLET. There was no money anywhere in this game: shops offer a trial phone and nothing to buy it with, and the job
# paid nothing. One balance, one payout on delivery, one line on screen - the spine the shops and the catalogue can hang on.
const PAY_DELIVERY := 725        # design's number, 20 Dec: the starter phone (5,800) divided by eight deliveries
var balance := 0
var owned: Array = []            # item ids the player owns; ids, not catalogue indices, so the catalogue can grow
var wallet: Label
var hud: Label
var note := 0.0                   # seconds a line stays on the job line
var note_text := ""
var noticed := {}                 # keeper kind -> the phone tier they have already remarked on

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
		# THE BALANCE, on the same layer as the job line. One Label, one text draw when it is on screen - not a mesh, and the
		# parent should hear the cost as a draw call. Amounts are placeholders; design sets them.
		wallet = Label.new()
		wallet.name = "WalletLine"
		wallet.add_theme_font_override("font", load(FONT))
		wallet.add_theme_font_size_override("font_size", 20)
		wallet.add_theme_color_override("font_color", Color(1, 1, 1))
		wallet.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		wallet.add_theme_constant_override("outline_size", 6)
		wallet.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wallet.position = Vector2(-150, 96)
		t.add_child(wallet)
		_show_balance()

# A keeper appears in the room when the room is built, and goes away with it. Each one stands behind his own shop's
# counter and faces the customer side: the cafe's counter is at the door end of the room, the konbini's runs along the
# back of the shop, so the spot is per shop (KEEPER_AT).
	_make_marks()
	_refresh_marker()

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

# WHICH PHONE THE PLAYER IS CARRYING. The shop's host keeps it in user://own_phone.cfg and the catalogue holds its price, so the
# tier is the catalogue's own number and not one invented here. No phone bought yet is tier 0.
func _own_phone() -> Dictionary:
	var mf = m.get("mapfly")
	var ph = mf.get("phone") if mf != null else null
	if ph == null: return {}
	var oid := String(ph.get("own_id"))
	if oid == "": return {}
	for p in m._catalog():
		if String(p.get("id", "")) == oid: return p
	return {}

func _phone_tier() -> int:
	var p := _own_phone()
	if p.is_empty(): return 0
	var price := int(p.get("price", 0))
	if price >= PHONE_TIER_2: return 3
	if price >= PHONE_TIER_1: return 2
	return 1

# One remark per keeper per upgrade, never twice for the same phone. Returned on its own rather than glued to the keeper's
# line, because _wrap re-flows whatever it is given: an appended "\n" used to come out mid-line.
func _notice_line(kind: String) -> String:
	var t := _phone_tier()
	if t <= int(noticed.get(kind, 0)): return ""
	noticed[kind] = t
	return String(NOTICE.get(t, ""))

func _say(kind: String, text: String) -> void:
	if not keepers.has(kind): return
	var lb: Label3D = keepers[kind]["bubble"]
	if m != null and m.player != null: SPEECH.face(lb, m.player.global_position)
	var body := _wrap(text)
	var extra := _notice_line(kind)
	if extra != "": body += "\n" + _wrap(extra)
	lb.text = body
	lb.visible = true
	keepers[kind]["cd"] = TALK_CD

func _hour() -> float:
	var dn = m.get_node_or_null("DayNight")
	return float(dn.hour) if dn != null else 0.0

# HOW LONG IS LEFT. The clock is a 24-hour loop, so a job taken at 22:00 has its deadline at 25:00 and half an hour later the
# clock reads 23.5 - fine - but at 00:30 it reads 0.5, and deadline minus hour is 24.5: a countdown that says twenty-four
# hours and never runs out. The window is never longer than DEADLINE_H, so a remainder longer than the window means the clock
# has come round past the deadline rather than sitting before it.
func _left() -> float:
	var l: float = fposmod(deadline - _hour(), 24.0)
	return 0.0 if l > DEADLINE_H else l

# A LINE ON THE JOB LINE. Used where the player needs to hear something and no keeper is in the room they are standing in.
func _note(t: String) -> void:
	note = NOTE_S
	note_text = t

func _player() -> Node3D:
	var p = m.get("player")
	return p if p is Node3D else null

func _process(dt: float) -> void:
	# THE CLOCK FIRST, WHATEVER IS ON SCREEN. The deadline is checked before the job line is drawn, because a line showing on
	# the HUD - a purchase, a refusal, the last failure - must not pause the countdown or hold off the fail for as long as it
	# stays up.
	if state == "carrying" and _left() <= 0.0: _fail("late")
	if hud != null:
		if note > 0.0:
			note = maxf(0.0, note - dt)
			hud.visible = true
			hud.text = note_text
			if note <= 0.0: hud.visible = state == "carrying"
		elif state == "carrying":
			var left := _left()
			hud.visible = true
			hud.text = "الطلب للكونبيني · %d:%02d" % [int(left), int(fmod(left, 1.0) * 60.0)]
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
	elif kind == SHOP_KIND: _at_shop()

func _at_shop() -> void:
	_say(SHOP_KIND, L_SHOP)

func _take(line: String) -> void:
	_say(START_KIND, line); state = "carrying"; deadline = _hour() + DEADLINE_H
	_refresh_marker()
	if m != null and m.has_method("save_now"): m.save_now("job taken")

func _at_start() -> void:
	match state:
		# A finished job is not the end of the work: the cafe hands out the next one, or a player delivers once and the loop
		# stops there for the rest of the save.
		"idle": _take(L_START_GIVE)
		"delivered": _take(L_START_DONE + "\n" + L_START_AGAIN)
		"carrying": _say(START_KIND, L_START_WAIT)
		# Retryable, and in one visit: the player has walked back to the cafe to hear this, so the next job is handed over in
		# the same breath instead of sending them away to come back for it.
		"failed": _take(L_START_LATE + "\n" + L_START_AGAIN)

func _at_end() -> void:
	if state != "carrying":
		_say(END_KIND, L_END_WRONG)
		return
	_say(END_KIND, L_END_TAKE); state = "delivered"
	_refresh_marker()
	# THE JOB PAYS. Until now a delivery ended in a line of dialogue and nothing else - the countdown, the deadline and the
	# fail state were all there, and the reward was a sentence. The balance is the first money in the game; what a delivery
	# is worth and what things cost are design's numbers, so the amount here is a named placeholder and not a decision.
	balance += PAY_DELIVERY
	_show_balance()
	if m != null and m.has_method("save_now"): m.save_now("delivery paid")

# BUYING. The catalogue already carries a price for every phone - design's numbers, not mine - so the loop is: the balance
# pays it, the item id is recorded, the balance line updates, and the purchase is saved on the spot. An item already owned is
# not bought twice, and a phone the player cannot afford is refused with a line rather than silently doing nothing.
func buy(p: Dictionary) -> bool:
	var id := String(p.get("id", ""))
	var price := int(p.get("price", 0))
	if id == "": return false
	# The refusal goes on the job line, not on the cafe keeper: a purchase happens at the phone shop, where that keeper is
	# not standing, so a refusal spoken by him is a refusal the player never sees.
	if owned.has(id):
		_note("عندك التليفون ده بالفعل")
		return false
	if balance < price:
		_note("مش معاك كفاية · محتاج ¥%d" % price)
		return false
	balance -= price
	owned.append(id)
	_show_balance()
	_note("اشتريت التليفون · فاضل ¥%d" % balance)
	if m != null and m.has_method("save_now"): m.save_now("purchase %s" % id)
	return true

func _show_balance() -> void:
	if wallet != null: wallet.text = "¥%d" % balance

func _fail(_why: String) -> void:
	state = "failed"
	_note(L_LATE_HUD)
	_refresh_marker()
	if m != null and m.has_method("save_now"): m.save_now("job failed")

# WHICH WAY TO WALK. The job already had a countdown, a deadline and a fail state, and nothing telling the player where the
# shop is. The map already carries findable targets - the bus and the train put a marker on the thumbnail and a distance
# and direction under it - so the job uses the same mechanism rather than inventing a second one: the shop you collect from
# while the job is on offer, the konbini once you are carrying. Nothing new is drawn and nothing is added to the frame; the
# marker is one more entry in a list the map already walks.
var _marks := {}   # state -> {node, label}
func _make_marks() -> void:
	var mf = m.get("mapfly")
	if mf == null: return
	for pair in [[START_KIND, "اطلب الطلب"], [END_KIND, "الكونبيني"]]:
		var kd := String(pair[0])
		var dr: Dictionary = {}
		for d in m.doors:
			if String(d.get("kind", "")) == kd: dr = d; break
		if dr.is_empty(): continue
		var n := Node3D.new(); n.name = "MissionMark_%s" % kd
		m.add_child(n)
		n.global_position = Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
		_marks[kd] = {"node": n, "label": String(pair[1])}

func _refresh_marker() -> void:
	var mf = m.get("mapfly")
	if mf == null or _marks.is_empty(): return
	var want := START_KIND if state == "idle" or state == "failed" else END_KIND
	if state == "delivered": want = ""
	var out: Array = []
	for t in mf.targets:
		if _marks.values().any(func(e): return e["node"] == t.get("node")): continue
		out.append(t)
	if want != "" and _marks.has(want): out.append(_marks[want])
	mf.targets = out
