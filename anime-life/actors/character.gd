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
# The player's own body, third person only. Ren v7 is authored to the player's ground speed: run 4.47 m/s against
# 4.4643, so it plays at rate 1.0 and the feet keep up. player_hero_v3 stays the fallback, and the fallback is real -
# if this file is missing the body is the hero and nothing else changes.
const REN := "res://assets/models/chars/ren_v7.glb"
# THE FIVE RESIDENTS (batch D, 2026-12-05). Full 52-bone VRoid rigs built on Hanae_v2b's skeleton with her clips
# carried unchanged, one mesh each, four materials: CLOTH (opaque 1024 atlas), HAIR and FACE (alpha-scissor cards),
# EYE (opaque 256). Heights 1.6120-1.6286 m, 4770-5616 tris, max 4 bone influences. They carry design_speed in the
# glTF animation extras (walk 1.477273, run 5.059), so _read_authored() takes it from the asset and the table below is
# only the cross-check - which means the walk must never be driven faster than 1.477 m/s or the stride outruns the
# clips and the garment fixes (Student waistband, ShopWorker apron, Shopper hem) stop being valid.
const RESIDENTS := {
	"res_salaryman": "res://assets/models/chars/resident_salaryman.glb",
	"res_shopworker": "res://assets/models/chars/resident_shopworker.glb",
	"res_olderwoman": "res://assets/models/chars/resident_olderwoman.glb",
	"res_shopper": "res://assets/models/chars/resident_shopper.glb",
	"res_student": "res://assets/models/chars/resident_student.glb",
}
# The residents ship with one neutral grey hair texture each and are meant to be tinted in the engine, so five bodies
# do not read as five clones. These multiply the grey, so they are darker than the colour they produce. OlderWoman keeps
# the grey close to as-shipped - it is her hair colour, not a placeholder.
const HAIR_TINT := {
	"res_salaryman": Color(0.16, 0.14, 0.13),
	"res_shopworker": Color(0.31, 0.21, 0.14),
	"res_olderwoman": Color(0.80, 0.79, 0.77),
	"res_shopper": Color(0.43, 0.27, 0.17),
	"res_student": Color(0.10, 0.10, 0.12),
}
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
# THE ALPHA CARDS. A VRoid character's hair and face are alpha-masked surfaces, and the loop below deliberately
# leaves non-opaque surfaces alone so the street bodies keep their pack materials. That is right for the street
# bodies and wrong for a VRoid face: left to the pack, the lash, brow and face cards draw as black rectangles in GL
# Compatibility. So a non-opaque surface that has a texture gets this card shader instead - the same one
# character_fumi.gd uses, which keeps two alpha paths and picks between them from the image, never from a file name:
#   - an image with an alpha channel uses that alpha as shipped (every PNG Hotaru sends);
#   - an image without one rebuilds alpha from luminance, because a JPEG card has no alpha and would otherwise draw
#     as one filled polygon.
# THE OUTLINE. The quality tiers have carried an "outline" flag since they were written - true on High and Ultra, and the
# settings screen has been printing "Outline on" for it - with nothing behind it. This is the thing behind it: an inverted
# hull, the classic toon outline, drawn as a second pass on the same material so it costs one extra draw per surface and
# nothing else. The hull is the same mesh pushed out along its normals and drawn with front faces culled, so only the
# silhouette shows. It is unshaded and does not cast shadows: an outline that changed with the sun would flicker.
const OUTLINE_SHADER := """shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;
uniform float width = 0.030;
uniform vec4 line_color : source_color = vec4(0.06, 0.06, 0.08, 1.0);
void vertex() {
	VERTEX += NORMAL * width;
}
void fragment() {
	ALBEDO = line_color.rgb;
}
"""
var _out_sh: Shader

# Behind the flag the tiers already carry, so High and Ultra get the outline and Economy and Balanced do not - which is
# exactly what the settings screen promises. Only opaque surfaces get a hull: an alpha card (hair, lashes) has no closed
# silhouette to push out, and a hull on one shows as a black smear rather than a line.
func _apply_outline(m: Material) -> void:
	if m == null: return
	if not bool(Quality.cfg().get("outline", false)): return
	if _out_sh == null: _out_sh = Shader.new(); _out_sh.code = OUTLINE_SHADER
	var om := ShaderMaterial.new(); om.shader = _out_sh
	om.set_shader_parameter("width", 0.030)
	m.next_pass = om

const CARD_SHADER := """shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_disabled, depth_prepass_alpha;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float empty = 0.6;
uniform bool use_tex_alpha = false;
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb * albedo_color.rgb;
	if (use_tex_alpha) {
		ALPHA = c.a;
	} else {
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		ALPHA = 1.0 - step(empty, lum);
	}
	// A face card is thin dark line art on transparency: a lash, a brow, a mouth. Mipmapping averages that line
	// towards the transparent texels around it, so by 3 m a 2-texel line arrives at alpha 0.2 and a flat 0.5 scissor
	// deletes the whole face. Lifting the low end keeps the line where it is and leaves solid texels alone.
	ALPHA = smoothstep(0.02, 0.30, ALPHA);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
var _card_sh: Shader

# ALPHA_NONE means the file has no transparency at all. ALPHA_BIT counts: a face card with hard-edged
# transparency is exactly the case this exists for, and requiring ALPHA_BLEND would send it down the luminance path.
func _has_alpha(tex: Texture2D) -> bool:
	if tex == null: return false
	var img := tex.get_image()
	if img == null: return false
	return img.detect_alpha() != Image.ALPHA_NONE

var _lit_sh: Shader

# The scale argument is applied to the holder, the same way character_fumi.gd applies its own, so a caller
# that asks for a size gets it. A factor of 1.0 sets nothing at all rather than assigning 1.0: that keeps
# every existing caller - the player and all five residents pass 1.0 - on exactly the node tree they had
# before, and it makes "the argument did nothing" impossible to mistake for the body being that size.
# A non-positive factor is refused rather than applied, because a zero or negative scale is never a size.
func setup(scale_factor: float = 1.0, pick_model: String = "") -> bool:
	add_to_group("people")
	# pick_model lets a caller choose the body (pedestrians use all of them); the player keeps the env var
	var which: String = pick_model if pick_model != "" else OS.get_environment("AL_PLAYER")
	# female had no branch at all, so "female" fell through to the hero body: the cycle never showed her
	var path: String = MALE_V5 if which == "v5" else (MALE if which == "v3" else (FEMALE if which == "female" else (REN if which == "ren" else HERO)))
	if RESIDENTS.has(which): path = RESIDENTS[which]
	if which == "ren" and not ResourceLoader.exists(path):
		push_warning("character.gd: %s is not in the project, falling back to the hero body" % path)
		path = HERO
	var ps = load(path)
	if ps == null: return false
	var hold := Node3D.new(); add_child(hold)
	hold.rotation_degrees.y = 180.0
	if not is_equal_approx(scale_factor, 1.0):
		if scale_factor <= 0.0:
			push_warning("character.gd: ignoring a scale of %f, keeping 1.0" % scale_factor)
		else:
			hold.scale = Vector3.ONE * scale_factor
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
		# A character is the one thing the player looks at all day, and a body with no shadow under it reads as a
		# sticker on the road. Casting costs one more draw per body into the shadow pass, inside a 26 m box.
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if m.mesh == null: continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null: continue
			# a cut-out or blended surface gets the card shader; everything else gets the toon ramp below
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				if mat.albedo_texture == null: continue
				if _card_sh == null: _card_sh = Shader.new(); _card_sh.code = CARD_SHADER
				var cm := ShaderMaterial.new(); cm.shader = _card_sh
				cm.set_shader_parameter("albedo_tex", mat.albedo_texture)
				# The hair tint is the one place a material name is the signal, because a resident's HAIR and FACE are
				# both alpha-scissor cards on a same-size texture and nothing in the image tells them apart. The name is
				# written by the exporter from the body's own material list, so it is exact for these five files.
				var tint: Color = HAIR_TINT[which] if (HAIR_TINT.has(which) and String(mat.resource_name).ends_with("_HAIR")) else Color(1, 1, 1)
				cm.set_shader_parameter("albedo_color", mat.albedo_color * tint)
				cm.set_shader_parameter("use_tex_alpha", _has_alpha(mat.albedo_texture))
				m.set_surface_override_material(i, cm)
				continue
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
			_apply_outline(sm)
			m.set_surface_override_material(i, sm)
	_play("idle")
	_make_contact_blob()
	return true

# CONTACT DARKENING UNDER A BODY. The player has had one since #5xx; the residents and street bodies never did, so every
# one of them stood on the pavement with nothing under their feet - the same "pasted on" read the building bases were
# given. Same trick as the player's blob and the district's base pass: one unshaded multiply quad, no SSAO (the phone
# tier cannot pay for it), 0.7 m across, a child of the body so it walks with them and needs no per-frame code.
func _make_contact_blob() -> void:
	if not bool(Quality.cfg().get("contact_shadow", false)): return
	if get_node_or_null("ContactShadow") != null: return
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64; gt.height = 64
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.62), Color(1, 1, 1, 0)])
	gt.gradient = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gt
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	var pm := PlaneMesh.new(); pm.size = Vector2(0.7, 0.7)
	var b := MeshInstance3D.new(); b.name = "ContactShadow"
	b.mesh = pm; b.material_override = m
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = Vector3(0.0, 0.03, 0.0)
	add_child(b)

func _play(n: String) -> void:
	if n == current: return
	current = n
	ap.play(n, LOCO_BLEND)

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
# cannot slide: the rate follows the speed. Walk 0.7-1.6 on 1.477273 covers 1.03-2.36 m/s, run 0.45-1.6
# on 5.0 covers 2.25-8.0 m/s.
# HOW THE AUTHORED SPEED IS OBTAINED. The standard is the PLANTED FOOT: during ground contact the foot is fixed
# in world space, so the body travels exactly the foot's backward travel through the body over that window, and
# the speed is that travel divided by the contact time. It holds whether or not the clip has a flight phase,
# because it only looks at the window where the foot is down.
# ANKLE SEPARATION (the maximum horizontal ankle split x cadence, 2/T) is only valid at or above about 40%
# contact. It assumes the body travels the split distance between footfalls, which is true for a walk, where a
# foot is down nearly all the time, and false for a run, where a long part of the travel happens with both feet
# in the air and none of it appears in the split. Applied to a run it reads about two thirds low.
# EVERY ROW MUST CARRY ITS CONTACT FRACTION, because that number is what tells the next reader whether the
# method behind the row was valid at all.
# THE TABLE STATES WHAT THE ASSETS IN THE GAME CURRENTLY ARE, NOT WHAT THE ART SHOULD BE. The street
# bodies (player_male_v5, player_male_v3, player_hero_v3_dance, player_female_v2) carry a 1.25 s walk
# whose geometric authored speed is 1.363 m/s raw and about 1.46 after the 7% ankle-separation bias
# correction calibrated on Hotaru's own clip. The fallback below carries the residents' number,
# 1.477273, because all five declare it in their extras and a body that declares nothing should not be
# warned on every load for disagreeing with a table that is the stale side; the street bodies sit 1.2%
# under it and keep their own per-file rows. Their pedestrians move at 1.06-1.44 m/s, which lands at
# 0.717-0.975, inside the clamp with no floor contact. Anything declaring
# design_speed in its animation extras overrides it, which is how the re-keyed characters (Hanae v2b,
# Ren v3b, Daiki b) get 1.477 without the table lying about everything else. The run clip takes over at 2.25; only acceleration crosses the band below it.
# SOURCE OF TRUTH IS THE ASSET: if the loaded model carries authored speeds in its glTF extras
# ("clip_speeds": {"walk": 1.477, "run": 5.0}) those win, and a disagreement with this table of more
# than 3% is logged loudly at load. This table is the fallback and the cross-check, not a second truth.
const CLIP_AUTHORED := {
	"walk": {"speed": 1.477273, "rate_min": 0.7, "rate_max": 1.6},
	# The run row is 5.0 because four of the five residents and four of the five street bodies declare 5.0 or
	# close to it. ren_v7 declares 4.470, which is a real 10.6% disagreement and logs one informational line
	# at every load. That line is expected: a per-file run override would be the only way to silence it, and
	# 4.47 would be the wrong default for the four residents that declare 5.059. Leave it.
	"run": {"speed": 5.0, "rate_min": 0.45, "rate_max": 1.6},
}
# WITHDRAWN 2026-12-05, and the record needs to say why. This table briefly carried per-model run speeds
# measured by ankle separation - 3.2414 (hero_v3), 3.4202 (male_v5, male_v3), 3.1844 (female_v2) - and the
# finding that the player's run slides 30%. Both were wrong. They were the ankle-separation method applied to a
# run, where it reads about two thirds low, and the finding followed from them: at the declared 5.0 the player's
# run plays at 4.4643/5.0 = 0.893 and the feet keep up. It was correct before we touched it, and those numbers
# made it worse. The correction came from Hotaru, measured by the planted foot: 2.4167 m of ankle travel over
# 0.4833 s of contact, 5.03-5.08 m/s, which is her design number. Do not re-derive a run speed from ankle
# separation, and do not trust a cross-check that agrees with the primary method - two methods that share an
# assumption are one method wearing two hats.
# WHAT THE PLAYER'S RUN DOES NOW: the ground speed is 5.0/1.12 = 4.4643 m/s, the clip plays at 0.893, the run
# cycle runs 0.8333 s and the feet keep up with the ground. Nothing here needs raising.
# THE WALKS STAY PER MODEL, because both methods agree on a walk - it is planted about half the cycle, which is
# the assumption ankle separation needs - and the pedestrians were within 4.4% of one shared 1.4. The figures
# below are ankle separation; the planted-foot figure for the walks is still owed and is the one to trust when
# it arrives.
const CLIP_AUTHORED_BY_FILE := {
	"player_hero_v3_dance.glb": {"walk": 1.3625},
	"player_male_v5.glb": {"walk": 1.4377},
	"player_male_v3.glb": {"walk": 1.4377},
	"player_female_v2.glb": {"walk": 1.3385},
}
# THE RUNS ARE ABSENT ON PURPOSE, and here is the measurement behind that, so the next person does not have to
# take it on trust. Measured 2026-12-05, Godot 4.3, GL Compatibility, in the engine, 180 samples per cycle.
# Contact = the foot within 2 cm of its own lowest point in the cycle. Planted speed = the horizontal ankle travel
# over a contact window divided by that window's duration. Ankle separation = the maximum horizontal split x 2/T.
#
#   model              run T    contact   planted speed   ankle sep   ratio
#   hanae_v2b          0.4667   38%       4.40 - 4.42     3.29        1.34
#   ren_v3b            0.4833   37%       4.37 - 4.46     3.30        1.34
#   daiki_b            0.5500   36-37%    4.35 - 4.48     3.28        1.35
#   player_hero_v3     0.8333   9-11%     UNMEASURABLE    3.24         -
#   player_male_v5     0.8333   8-11%     UNMEASURABLE    3.42         -
#   player_male_v3     0.8333   8-11%     UNMEASURABLE    3.42         -
#   player_female_v2   0.8333   9-11%     UNMEASURABLE    3.18         -
#
# THE FOUR STREET BODIES ARE UNMEASURABLE, NOT UNKNOWN. At 8-11% contact there is barely a stance window to divide
# by, and the two feet disagree by 25% when you try - 5.22 against 4.18 m/s on hero_v3. That is the broken walk we
# already know about, and it is fixed by re-keying the clips, not by choosing whichever of those numbers looks
# better. The run falls back to the 5.0 above and nobody should invent a row to fill the space.
# THE ANSWER MOVES WITH THE CONTACT DEFINITION, which is why every row carries its fraction. A 2 cm window puts
# ren_v3b's contact at 37% and its planted speed at 4.4 m/s; Hotaru's own measurement calls contact at 31% and the
# same travel over 0.15 s reads 5.03-5.08. Neither is wrong - they are the same method with the window drawn in a
# different place - and the ratio between the methods is the stable part: about 1.34 here, about 1.5 against her
# figure. So ankle separation reads a quarter to a third low on a run, and that is the number to remember.
# THE LOCOMOTION CROSSFADE. Every change of clip goes through _play() below, which hands this to
# AnimationPlayer.play() as the blend time, so idle, walk and run cross-fade into each other in both directions
# on every clip-driven character, with no per-character tuning.
# WHY IT EXISTS AND WHY IT IS A CONSTANT: the hips sit at a different height in the two clips, so an instant
# switch moves them in one frame. Measured on player_hero_v3_dance, walk to run, hips world Y every frame:
# with this at 0 the hips step 4.27 cm in a single frame (4.19-4.51 cm across the four street bodies), and with
# it at 0.15 the worst single frame is 0.43 cm (0.43-0.46), the same travel spread over about 25 frames. The
# 7.7 cm the art was chasing on Ren is the same thing: a pose difference, not a defect in the clip.
# IT IS INVISIBLE, which is why tests/locoblend.gd exists: nothing on screen says this number is doing anything,
# and setting it to 0 changes no pose at any single instant - it only removes the travel between two poses.
const LOCO_BLEND := 0.15      # seconds to cross-fade between idle, walk and run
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
