extends Node3D
# Lamps and sounds for the vehicle the player drives (Hotaru driving pack v1.2b and vehicle sounds pack, see assets/audio/vehicles/CREDITS.md).
# Lamp meshes exist only while somebody sits in the vehicle, so a parked vehicle costs no extra draws on the phone. One SpotLight3D per vehicle, no shadows.
# the bus idle file starts with a 1.5 s engine start ramp: loops and crossfades skip it so the start does not repeat every 12 s
const IDLE_SKIP := 1.5
const AUD := "res://assets/audio/vehicles/"
const MOD := "res://assets/models/driving/"
var key := "bus_enter"
var kind := "bus"          # "bus" or "car"
var mounts := {}
var lamps := {}            # name -> {off, on, node}
var spot: SpotLight3D
var eng: AudioStreamPlayer
var eng2: AudioStreamPlayer   # second player: crossfade for loops that are not seamless
var one: AudioStreamPlayer
var tick: AudioStreamPlayer
var speed := 0.0
var running := false
var _cf := 0.0
var _cf_len := 0.0
var _tick_t := -1.0
var _blink_prev := false
var _braking := false
var _sc := {}
var _active := false
var _sig := ""

# the same sound for the other players in the session, played where the car is
func _net_snd(n: String) -> void:
	var net := get_tree().root.find_child("NetPlay", true, false)
	if net != null: net.net_sound(n, global_position)

func _snd(n: String) -> AudioStream:
	if not _sc.has(n): _sc[n] = load(AUD + n + ".ogg")
	return _sc[n]

func _loop(n: String) -> AudioStream:
	var s: AudioStreamOggVorbis = (load(AUD + n + ".ogg") as AudioStreamOggVorbis).duplicate()
	s.loop = true; return s

func setup(k: String, knd: String) -> void:
	key = k; kind = knd
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicle_lamp_mounts.json"))
	mounts = m[k]
	for nm in ["eng", "eng2", "one", "tick"]:
		var p := AudioStreamPlayer.new(); p.name = nm; p.volume_db = -6.0; add_child(p); set(nm, p)
	tick.volume_db = -10.0; eng2.volume_db = -80.0

func _mod(name: String) -> Node3D:
	return (load(MOD + name + ".glb") as PackedScene).instantiate()

func _put(name: String, mod: String, pos: Vector3, rear: bool, mirror: bool) -> void:
	var n := _mod(mod); n.position = Vector3(-pos.x if mirror else pos.x, pos.y, pos.z)
	if rear: n.rotation_degrees.y = 180.0
	if mirror: n.scale.x = -1.0
	add_child(n); lamps.get_or_add(name, []).append(n)

func _build_lamps() -> void:
	if spot != null: return
	var c := "bus" if kind == "bus" else "car"
	var h: Dictionary = mounts.headlight; var i: Dictionary = mounts.indicator; var t: Dictionary = mounts.taillight; var r: Dictionary = mounts.reverse
	for side in ([false, true] if kind == "bus" else []):   # the car body is hidden while you sit in it, so its lamp meshes would float in the view: only its headlight beam is kept
		_put("head_off", "veh_headlight_%s_off" % c, Vector3(h.x, h.y, h.z), false, side)
		_put("head_on", "veh_headlight_%s_on" % c, Vector3(h.x, h.y, h.z), false, side)
		_put("ind_off", "veh_indicator_%s_off" % c, Vector3(i.x, i.y, i.z), false, side)
		_put("ind_on", "veh_indicator_%s_on" % c, Vector3(i.x, i.y, i.z), false, side)
		_put("tail_off", "veh_taillight_%s_off" % c, Vector3(t.x, t.y, t.z), true, side)
		_put("tail_run", "veh_taillight_%s_run" % c, Vector3(t.x, t.y, t.z), true, side)
		_put("tail_brake", "veh_taillight_%s_brake" % c, Vector3(t.x, t.y, t.z), true, side)
		_put("rev_off", "veh_reverse_off", Vector3(r.x, r.y, r.z), true, side)
		_put("rev_on", "veh_reverse_on", Vector3(r.x, r.y, r.z), true, side)
	spot = SpotLight3D.new(); spot.spot_range = 28.0; spot.spot_angle = 32.0; spot.light_energy = 2.0; spot.shadow_enabled = false
	spot.position = Vector3(0, mounts.headlight.y, mounts.headlight.z - 0.2); spot.visible = false; add_child(spot)

func _vis(names: Array, on: bool, side := 0) -> void:
	for nm in names:
		if not lamps.has(nm): continue
		for k in range(lamps[nm].size()):
			# k even = right lamp (x as is), odd = left; side -1 left, +1 right, 0 both
			var left: bool = k % 2 == 1
			lamps[nm][k].visible = on and (side == 0 or (side < 0) == left)

func lamps_update(h: CanvasLayer) -> void:
	if not h.active:
		_active = false
		for nm in lamps:
			for n in lamps[nm]: (n as Node3D).queue_free()
		lamps.clear()
		if spot != null: spot.queue_free(); spot = null
		return
	_active = true
	_build_lamps()
	var lit: bool = h.lights_on and h.engine_on
	_vis(["head_off"], not lit); _vis(["head_on"], lit); spot.visible = lit
	var bl: bool = h.blink_on(-1); var br: bool = h.blink_on(1)
	_vis(["ind_off"], true); _vis(["ind_on"], false)
	_vis(["ind_off"], not bl, -1); _vis(["ind_on"], bl, -1)
	_vis(["ind_off"], not br, 1); _vis(["ind_on"], br, 1)
	var brk: bool = h.brake > 0.5 and h.engine_on
	_vis(["tail_off"], not (h.engine_on and (lit or brk))); _vis(["tail_run"], h.engine_on and lit and not brk); _vis(["tail_brake"], brk)
	var rev: bool = h.engine_on and speed < -0.05
	_vis(["rev_off"], not rev); _vis(["rev_on"], rev)

func engine(on: bool) -> void:
	running = on
	if on:
		one.stream = _snd("engine_start_b" if kind == "car" else "engine_start_a"); one.play()
		_net_snd("engine_start_b" if kind == "car" else "engine_start_a")
		_cf = 0.0
	else:
		eng.stop(); eng2.stop(); one.stream = _snd("engine_off"); one.play()
		_net_snd("engine_off")

func horn() -> void:
	var p := AudioStreamPlayer.new(); p.stream = _snd("horn_bus" if kind == "bus" else "horn_car"); p.volume_db = -4.0; add_child(p)
	p.finished.connect(p.queue_free); p.play()
	_net_snd("horn_bus" if kind == "bus" else "horn_car")

func door(opened: bool) -> void:
	var p := AudioStreamPlayer.new(); p.stream = _snd(("door_open_car" if opened else "door_close_car")); p.volume_db = -6.0; add_child(p)
	p.finished.connect(p.queue_free); p.play()
	_net_snd("door_open_car" if opened else "door_close_car")

func update(h: CanvasLayer, spd: float, dt: float) -> void:
	speed = spd
	if not _active: return
	if running and not one.playing and not eng.playing and not eng2.playing:
		# the start sound ended: the loop takes over
		eng.stream = _loop("engine_loop_car_a") if kind == "car" else _snd("bus_engine_idle_diesel")
		eng.volume_db = -8.0; eng.play(0.0 if kind == "car" else IDLE_SKIP)
		_cf_len = 0.0 if kind == "car" else eng.stream.get_length()
	if running:
		var k: float = clampf(absf(spd) / 11.0, 0.0, 1.0)
		var ps: float = (0.75 + 1.1 * k + 0.25 * h.gas) if kind == "car" else (0.9 + 0.5 * k + 0.1 * h.gas)
		eng.pitch_scale = ps; eng2.pitch_scale = ps
		# crossfade for the bus idle (12 s file, not seamless): start eng2 0.8 s before eng ends, and swap
		if _cf_len > 0.0 and eng.playing:
			var left: float = _cf_len / ps - eng.get_playback_position() / ps
			if left < 0.8 and not eng2.playing:
				eng2.stream = eng.stream; eng2.volume_db = -80.0; eng2.play(IDLE_SKIP)
			if eng2.playing:
				var f: float = clampf(1.0 - left / 0.8, 0.0, 1.0)
				eng.volume_db = lerpf(-8.0, -60.0, f); eng2.volume_db = lerpf(-60.0, -8.0, f)
				if not eng.playing or left <= 0.02:
					var t := eng; eng = eng2; eng2 = t; eng2.stop()
	var brk: bool = h.brake > 0.5 and spd > 2.0
	if brk and not _braking:
		var p := AudioStreamPlayer.new(); p.stream = _snd("brake_screech" if kind == "car" else "bus_pneumatic_brake_release"); p.volume_db = -8.0; add_child(p)
		p.finished.connect(p.queue_free); p.play()
		_net_snd("brake_screech" if kind == "car" else "bus_pneumatic_brake_release")
	_braking = brk
	var sig := "%s%s%s%s" % [h.brake > 0.5, h.engine_on, speed < -0.05, h.lights_on]
	if sig != _sig: _sig = sig; lamps_update(h)
	var bn: bool = h.blink_on(-1) or h.blink_on(1)
	if bn and not _blink_prev:
		tick.stream = _snd("turn_signal"); tick.play(0.58); _tick_t = 0.22
		lamps_update(h)
	elif _blink_prev and not bn: lamps_update(h)
	_blink_prev = bn
	if _tick_t > 0.0:
		_tick_t -= dt
		if _tick_t <= 0.0: tick.stop()
