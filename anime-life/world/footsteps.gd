extends Node
# Footsteps (Hotaru's set v1: asphalt / grass / wood, three takes each). The player hears their own steps,
# the other players hear them where the avatar stands, so a friend walking behind you is audible.
# The surface comes from what is actually under the feet: wood inside a building, asphalt on a road or a sidewalk,
# grass everywhere else. One step every STRIDE metres of walking, three takes picked in turn, slight pitch variation.
const DIR := "res://assets/audio/footsteps/"
const STRIDE := 0.72      # metres between two steps at walking speed
const GAIN := -9.0        # dB for our own steps; the 3D ones fall off with distance on their own
var player: CharacterBody3D
var net: Node = null
var _snd := {}            # surface -> [AudioStream]
var _local: AudioStreamPlayer
var _3d := {}             # peer id -> AudioStreamPlayer3D
var _walked := 0.0
var _i := {}
var _roads: Array = []
var _rw := 13.0

func _ready() -> void:
	for surf in ["asphalt", "grass", "wood"]:
		var list: Array = []
		for i in [1, 2, 3]:
			var p := "%sfootstep_%s_%d.ogg" % [DIR, surf, i]
			if ResourceLoader.exists(p):
				var s = load(p)
				if s != null: list.append(s)
		if list.is_empty(): push_warning("footsteps: no ogg for %s" % surf)
		_snd[surf] = list; _i[surf] = 0
	_local = AudioStreamPlayer.new(); _local.name = "Local"; _local.volume_db = GAIN; add_child(_local)
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/district.json"))
	if typeof(d) == TYPE_DICTIONARY:
		_roads = d.get("roads", []); _rw = float(d.get("road_width", 13.0))

func _process(dt: float) -> void:
	if player == null: return
	if net != null and net.has_signal("stepped") and not net.stepped.is_connected(_on_step):
		net.stepped.connect(_on_step)
	if player.fly or player.sitting or not player.is_on_floor():
		_walked = 0.0; return
	var v: Vector3 = player.velocity; v.y = 0.0
	if v.length() < 1.2: return      # standing or barely moving: no steps
	_walked += v.length() * dt
	if _walked >= STRIDE:
		_walked -= STRIDE
		_play_local(surface_at(player.global_position))

# what is under the feet: wood indoors, asphalt on a road or a sidewalk, grass otherwise
func surface_at(pos: Vector3) -> String:
	if player != null and player.indoor: return "wood"
	for r in _roads:
		var half: float = _rw * 0.5
		var a := float(r.get("from", 0.0)); var b := float(r.get("to", 0.0))
		var lo: float = minf(a, b); var hi: float = maxf(a, b)
		var at := float(r.get("at", 0.0))
		var along: float = pos.z if String(r.get("axis", "z")) == "z" else pos.x
		var across: float = pos.x if String(r.get("axis", "z")) == "z" else pos.z
		if along < lo or along > hi or absf(across - at) > half: continue
		if r.has("gap") and along > float(r.gap[0]) and along < float(r.gap[1]): continue
		return "asphalt"
	if pos.y > 0.2: return "asphalt"    # standing on a sidewalk slab (they sit 0.35 above the ground)
	return "grass"

func _pick(surf: String) -> AudioStream:
	var list: Array = _snd.get(surf, [])
	if list.is_empty(): return null
	var i: int = int(_i.get(surf, 0)); _i[surf] = (i + 1) % list.size()
	return list[i]

func _play_local(surf: String) -> void:
	var s := _pick(surf)
	if s == null or _local == null: return
	_local.stream = s; _local.pitch_scale = randf_range(0.95, 1.05); _local.play()
	if net != null and net.on and net.has_method("step"): net.step(surf)   # the others hear it where our avatar is

# a friend's step: played at their avatar, so it comes from the right direction and fades with distance
func _on_step(who: int, surf: String) -> void:
	if net == null or not net.avatars.has(who): return
	var p3: AudioStreamPlayer3D = _3d.get(who, null)
	if p3 == null or not is_instance_valid(p3):
		p3 = AudioStreamPlayer3D.new(); p3.name = "Step_%d" % who; p3.volume_db = GAIN
		p3.unit_size = 6.0; p3.max_distance = 30.0; p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		(net.avatars[who] as Node).add_child(p3); _3d[who] = p3
	var s := _pick(surf)
	if s == null: return
	p3.stream = s; p3.pitch_scale = randf_range(0.95, 1.05); p3.play()
