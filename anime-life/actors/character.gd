extends Node3D
# TWO SKELETON CONVENTIONS LIVE IN THIS PROJECT. Do not mix them, and never hardcode a bone name.
#   - The four street bodies (player_male_v5, player_male_v3, player_female_v2, player_hero_v3_dance) are an 18-bone
#     rig: root, hips, spine, chest, neck, head, upperarm.L, forearm.L, hand.L, upperarm.R, forearm.R, hand.R,
#     thigh.L, shin.L, foot.L, thigh.R, shin.R, foot.R. The side is a dot suffix, so a lookup is exact and
#     case-sensitive: "upperarm.L", never "UpperArm_L".
#   - fumi.glb and Hotaru's characters (Daiki and after) are full 52-bone VRoid rigs: J_Bip_C_Hips, J_Bip_L_UpperLeg
#     and so on. character_fumi.gd uses those names and only those models answer to them.
# Any code that walks a skeleton by name must take the names from the Skeleton3D it is holding, or it will silently do
# nothing on one of the two families.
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

# The same three-band toon ramp the player uses, so a lit player does not stand next to a flat pedestrian.
const LIT_SHADER := """shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_tex = true;
uniform bool use_vcol = false;
uniform float band_mid = 0.86;
uniform float band_low = 0.70;
void fragment() {
	vec3 a = albedo_color.rgb;
	if (has_tex) a *= texture(albedo_tex, UV).rgb;
	if (use_vcol) a *= COLOR.rgb;
	ALBEDO = a;
}
void light() {
	float ndl = dot(normalize(NORMAL), normalize(LIGHT));
	float band = ndl > 0.42 ? 1.0 : (ndl > -0.02 ? band_mid : band_low);
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
}
"""
var _lit_sh: Shader

func setup(_scale_factor: float = 1.0, pick_model: String = "") -> bool:
	# pick_model lets a caller choose the body (pedestrians use all of them); the player keeps the env var
	var which: String = pick_model if pick_model != "" else OS.get_environment("AL_PLAYER")
	# female had no branch at all, so "female" fell through to the hero body: the cycle never showed her
	var ps = load(MALE_V5 if which == "v5" else (MALE if which == "v3" else (FEMALE if which == "female" else HERO)))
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
	_read_authored(ps.resource_path if ps != null else "", inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.mesh == null: continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			# only opaque surfaces: a cut-out or blended surface keeps the pack's own material
			if mat == null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			# v5 and v3 carry no texture at all and paint the body from the vertex colours, so a surface is
			# paintable if it has either. A surface can have both: the hero body carries the face atlas as its
			# texture AND paints its clothes from vertex colours, so the two are independent - gating the vertex
			# colours on the absence of a texture is what turned the hero body white.
			var has_tex := mat.albedo_texture != null
			if not has_tex and not mat.vertex_color_use_as_albedo: continue
			if _lit_sh == null: _lit_sh = Shader.new(); _lit_sh.code = LIT_SHADER
			var sm := ShaderMaterial.new(); sm.shader = _lit_sh
			if has_tex: sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
			sm.set_shader_parameter("has_tex", has_tex)
			sm.set_shader_parameter("use_vcol", mat.vertex_color_use_as_albedo)
			sm.set_shader_parameter("albedo_color", mat.albedo_color)
			m.set_surface_override_material(i, sm)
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

# Authored ground speed of each locomotion clip in m/s, with that clip's own playback-rate clamp.
# Playback rate is derived as speed / authored instead of tuned by eye against a divisor, so a clip
# cannot slide: the rate follows the speed. Walk 0.7-1.6 on 1.4 covers 0.98-2.24 m/s, run 0.45-1.6
# on 5.0 covers 2.25-8.0 m/s.
# HOW THE AUTHORED SPEED IS OBTAINED, so the next person does not repeat a mistake made here: authored
# speed = step length x cadence, where step is the maximum horizontal ankle separation in the cycle and
# cadence is 2/T. Stance-travel-per-second is kept only as a cross-check: on a clip with a short stance
# window it samples the fast bottom of the foot's arc and reports a speed the skeleton cannot produce.
# THE TABLE STATES WHAT THE ASSETS IN THE GAME CURRENTLY ARE, NOT WHAT THE ART SHOULD BE. The street
# bodies (player_male_v5, player_male_v3, player_hero_v3_dance, player_female_v2) carry a 1.25 s walk
# whose geometric authored speed is 1.363 m/s raw and about 1.46 after the 7% ankle-separation bias
# correction calibrated on Hotaru's own clip, so 1.40 is the fallback. Their pedestrians move at
# 1.06-1.44 m/s, which lands at 0.757-1.029, inside the clamp with no floor contact. Anything declaring
# design_speed in its animation extras overrides it, which is how the re-keyed characters (Hanae v2b,
# Ren v3b, Daiki b) get 1.477 without the table lying about everything else. The run clip takes over at 2.25; only acceleration crosses the band below it.
# SOURCE OF TRUTH IS THE ASSET: if the loaded model carries authored speeds in its glTF extras
# ("clip_speeds": {"walk": 1.477, "run": 5.0}) those win, and a disagreement with this table of more
# than 3% is logged loudly at load. This table is the fallback and the cross-check, not a second truth.
const CLIP_AUTHORED := {
	"walk": {"speed": 1.4, "rate_min": 0.7, "rate_max": 1.6},
	"run": {"speed": 5.0, "rate_min": 0.45, "rate_max": 1.6},
}
# WHY THE RUN IS NOT RAISED BACK TO 5.0 FOR A SHORT-STRIDE CLIP, and what to do instead.
# A clip's authored speed comes from the clip: stride (the maximum horizontal ankle separation in the cycle)
# times cadence (2/T). If the engine wants to go faster than the clip can cover, there are two honest answers
# and one dishonest one. Honest: re-author the clip with a longer stride, or lower the speed to what the clip
# can do. Dishonest: raise the playback rate, because the feet then move faster than the ground and the walk
# turns into a scuttle - a 3.3 m/s run clip played at 5.0 is a 0.32 s cycle, about six footfalls a second.
# Worked example, decided 2026-12-05: Ren v3b's run clip measures 3.30 m/s by stride times cadence (3.53 with
# the 7% ankle-separation correction), and it is driven at 3.5 m/s against a 1.4 walk - 2.5x, an ordinary
# run-to-walk ratio - with the clip left exactly as authored. Do not "fix" a slide by putting the number back.
# MEASURED PER MODEL, for the models whose own file declares nothing. Measured 2026-12-05, Godot 4.3,
# GL Compatibility, in the engine: stride = the maximum horizontal ankle separation over one cycle,
# cadence = 2/T, 180 samples per cycle, the foot bone read from the skeleton itself (foot.L / foot.R on the
# 18-bone rigs, J_Bip_L_Foot / J_Bip_R_Foot on the VRoid rigs). Raw numbers, no bias correction applied.
# Why per model: one average would leave the fastest clip 5% sliding and the slowest 7%, and the point of the
# numbers is that the feet stop skating. Re-measure with the same method if a clip is re-authored; do not edit
# these by feel. The full table for every character in the repo (including the VRoid ones, which declare their
# own walk speed in the file) is in the PR that introduced this.
const CLIP_AUTHORED_BY_FILE := {
	"player_hero_v3_dance.glb": {"walk": 1.3625, "run": 3.2414},
	"player_male_v5.glb": {"walk": 1.4377, "run": 3.4202},
	"player_male_v3.glb": {"walk": 1.4377, "run": 3.4202},
	"player_female_v2.glb": {"walk": 1.3385, "run": 3.1844},
}
# The walks are per model for the same reason: against one shared 1.4 the pedestrians were within 4.4%, and a row
# that is exact for run and approximate for walk is a row the next reader cannot trust. Their ground speeds do not
# change - 1.0625, 1.4375 and 1.8125 m/s from world/pedestrians.gd - so what moves is the playback rate and the
# amount the feet skate, by up to 4.4% and in the direction of no skate.
# WHAT THE PLAYER'S RUN DOES WITH THESE NUMBERS, so nobody "fixes" it later: the ground speed does not change,
# 5.0/1.12 = 4.4643 m/s, only the playback rate does - from 0.893 against a 5.0 table entry to about 1.38
# against hero_v3's measured 3.2414 - so the legs move at the speed the body is actually travelling. At that
# rate the run cycle goes 0.8333 s to about 0.605 s, roughly 3.3 footfalls a second: a proper fast run, with
# almost no headroom left. Any ground speed much above 4.5 asks this clip to do more than a run can do, and the
# answer is a longer-stride clip, never a higher rate.
const RUN_AT := 2.25          # m/s at which the run clip takes over from the walk clip
const IDLE_BELOW := 0.3
const SPEED_MISMATCH := 0.03  # fractional disagreement between asset and table that is worth shouting about
var clip_authored := {}       # per-instance: table, overridden by whatever the asset declares
static var _authored_cache := {}   # model path -> {clip: m_per_s}, parsed once per model, not once per spawn

func _read_authored(path: String, inst: Node3D) -> void:
	clip_authored = {}
	for k in CLIP_AUTHORED: clip_authored[k] = CLIP_AUTHORED[k].duplicate()
	var fname := path.get_file()
	if CLIP_AUTHORED_BY_FILE.has(fname):
		for k in CLIP_AUTHORED_BY_FILE[fname]:
			if clip_authored.has(k): clip_authored[k]["speed"] = float(CLIP_AUTHORED_BY_FILE[fname][k])
	var from_asset := {}
	# 1. Animation-level extras, the native glTF shape and what Hotaru writes:
	#    animations[i].extras.design_speed = {"clip": "walk", "m_per_s": 1.477273}
	# Godot's importer does not carry animation extras into the Animation resource (verified: get_meta_list() is
	# empty on an imported clip that has them), so the GLB's JSON chunk is read directly. In an export that keeps
	# only the imported scene this read fails and the table below is the fallback.
	if path != "" and _authored_cache.has(path):
		from_asset = _authored_cache[path].duplicate()
	elif path != "" and FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			f.seek(12); var jlen := f.get_32(); f.seek(20)
			var parsed = JSON.parse_string(f.get_buffer(jlen).get_string_from_utf8())
			if parsed is Dictionary and parsed.has("animations"):
				for a in parsed["animations"]:
					var ex = a.get("extras", null)
					if ex is Dictionary and ex.has("design_speed"):
						var d = ex["design_speed"]
						if d is Dictionary:
							var cn := str(d.get("clip", a.get("name", "")))
							if cn != "": from_asset[cn] = float(d.get("m_per_s", 0.0))
			_authored_cache[path] = from_asset.duplicate()
	# 2. Model-level extras, the older shape, only for clips the animation extras did not cover.
	var declared = inst.get_meta("clip_speeds", null)
	if declared == null: declared = inst.get_meta("clip_speed", null)
	if declared is Dictionary:
		for k in declared:
			if not from_asset.has(str(k)): from_asset[str(k)] = float(declared[k])
	elif declared != null:
		push_warning("character.gd: clip_speeds in the asset is not a dictionary, ignoring it")
	for k in from_asset:
		if not clip_authored.has(k): continue
		if OS.is_debug_build():
			print("character.gd: %s %s authored %.4f m/s from the asset, table says %.4f" % [path.get_file(), k, from_asset[k], float(clip_authored[k]["speed"])])
		var v: float = from_asset[k]
		var t := float(clip_authored[k]["speed"])
		if v <= 0.0:
			push_warning("character.gd: asset declares %s at %.3f m/s, which is not usable - keeping the table" % [k, v])
			continue
		if t > 0.0 and absf(v - t) / t > SPEED_MISMATCH:
			push_warning("character.gd: asset says %s is authored %.3f m/s, table says %.3f m/s - the asset wins, fix the table or the clip" % [k, v, t])
		clip_authored[k]["speed"] = v

func animate(speed: float, _dt: float) -> void:
	if ap == null: return
	if dancing != "": return
	var clip := "idle"
	if speed > RUN_AT: clip = "run"
	elif speed > IDLE_BELOW: clip = "walk"
	_play(clip)
	if clip_authored.has(clip):
		var a: Dictionary = clip_authored[clip]
		ap.speed_scale = clampf(speed / float(a["speed"]), float(a["rate_min"]), float(a["rate_max"]))
	else:
		ap.speed_scale = 1.0
