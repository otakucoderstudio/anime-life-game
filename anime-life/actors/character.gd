extends Node3D
# Third-person character: Hotaru player_female.glb / player_male.glb (18 bones, 5 clips: idle, walk, run, sit, wave).
# Glb front is +Z, the player body faces local -Z, so the model sits in a node turned 180 degrees. Falls back to the fumi VRoid script if the file is missing.
const FEMALE := "res://assets/models/chars/player_female_v2.glb"
const MALE := "res://assets/models/chars/player_male_v3.glb"
const MALE_V5 := "res://assets/models/chars/player_male_v5.glb"
const HERO := "res://assets/models/chars/player_hero_v3_dance.glb"   # Hotaru hero v3 plus the three dance clips (same 18-bone rig), textured face
const USE_MALE := true
var ap: AnimationPlayer
var current := ""
var wave_left := 0.0
var dancing := ""      # dance clip playing, empty when not dancing

func setup(_scale_factor: float = 1.0, pick_model: String = "") -> bool:
	# pick_model lets a caller choose the body (pedestrians use all of them); the player keeps the env var
	var which: String = pick_model if pick_model != "" else OS.get_environment("AL_PLAYER")
	var ps = load(MALE_V5 if which == "v5" else (MALE if which == "v3" else HERO))
	if ps == null: return false
	var hold := Node3D.new(); add_child(hold)
	hold.rotation_degrees.y = 180.0
	var inst: Node3D = ps.instantiate(); hold.add_child(inst)
	ap = inst.find_child("AnimationPlayer", true, false)
	if ap == null: return false
	for n in ["idle", "walk", "run", "dance_bounce", "dance_sway", "dance_spin"]:
		if ap.has_animation(n): ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for n in ["idle", "walk", "run"]:
		if not ap.has_animation(n): return false
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_play("idle")
	return true

func _play(n: String) -> void:
	if n == current: return
	current = n
	ap.play(n, 0.15)

# speed in m/s, called every physics frame by the player
# Dance clips: Hotaru dance loops v1, keyed on the same rig, looped here. Walking out of the floor stops them.
func dance(clip: String) -> void:
	if ap == null or not ap.has_animation(clip): return
	dancing = clip
	ap.play(clip, 0.2)

func stop_dance() -> void:
	if dancing == "": return
	dancing = ""
	_play("idle")

func animate(speed: float, _dt: float) -> void:
	if ap == null: return
	if dancing != "": return
	if speed > 5.5: _play("run")
	elif speed > 0.3: _play("walk")
	else: _play("idle")
	if speed > 0.3: ap.speed_scale = clampf(speed / 2.5, 0.6, 2.0) if current == "walk" else 1.0
	else: ap.speed_scale = 1.0
