extends Node3D
# Third-person character: the VRoid "fumi" model from the old game (assets only), posed in code (no animation clips exist).
# Arms are brought down from the T-pose; legs and arms swing with walk speed. Faces local -Z like the player body.
const MODEL := "res://assets/models/chars/fumi.glb"
const BONES := {"legl": "J_Bip_L_UpperLeg", "legr": "J_Bip_R_UpperLeg", "arml": "J_Bip_L_UpperArm", "armr": "J_Bip_R_UpperArm"}
const ARM_DOWN := {"arml": 1.35, "armr": -1.35}
# One hair colour for the whole head. The pack tints the front strands beige and the back hair and one side strand
# purple (0.73, 0.52, 0.85), which reads as a purple patch behind the ears; the hair textures are neutral greyscale, so
# the albedo colour is the whole hair colour.
const HAIR_TINT := Color(0.9872, 0.8622, 0.8103)
# The lash, brow and eyeline cards cut their shape out of the texture's alpha, and there are two kinds of card texture in
# this project, so this shader keeps two alpha paths:
#   - A card that carries its own alpha channel (PNG, which is every character Hotaru sends from Daiki on) uses that
#     alpha as shipped. Nothing is inferred from the colours.
#   - The old fumi pack ships its cards as JPEG, and a JPEG has no alpha channel, so the whole card drew as one filled
#     polygon. In those textures the empty part of the card is white and the lash is dark, so the alpha is rebuilt from
#     luminance instead.
# The branch is chosen once per material in setup(), from the image itself, never from the file name or the pack.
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
		ALPHA = c.a;                                  // the image has an alpha channel: use it as shipped
	} else {
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));   // no alpha in the file: rebuild it from luminance
		ALPHA = 1.0 - step(empty, lum);
	}
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
const LIT_SHADER := """shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled, depth_prepass_alpha;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool use_normal = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float band_mid = 0.86;
uniform float band_low = 0.70;
uniform float normal_strength = 0.0;
uniform float edge = 0.05;
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb * albedo_color.rgb;
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
void light() {
	float ndl = dot(normalize(NORMAL), normalize(LIGHT));
	// a narrow soft edge instead of a hard threshold: on a round cheek a hard cut reads as a straight
	// diagonal across the face, while the same cut with a few degrees of falloff follows the form
	float band = mix(band_low, band_mid, smoothstep(-0.10 - edge, -0.10 + edge, ndl));
	band = mix(band, 1.0, smoothstep(0.30 - edge, 0.30 + edge, ndl));
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
}
"""
var _lit_sh: Shader
var _card_sh: Shader
var sk: Skeleton3D
var idx := {}
var rest := {}
var phase := 0.0
var amp := 0.0


# Lit toon version of a pack material: three bands from the world sun, normal map if the pack ships one.
func _lit(mat: BaseMaterial3D, tint: Color, vertex_color: bool) -> ShaderMaterial:
	if _lit_sh == null: _lit_sh = Shader.new(); _lit_sh.code = LIT_SHADER
	var sm := ShaderMaterial.new(); sm.shader = _lit_sh
	sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
	sm.set_shader_parameter("albedo_color", tint)
	if mat.normal_texture != null and mat.normal_enabled:
		sm.set_shader_parameter("normal_tex", mat.normal_texture)
		sm.set_shader_parameter("use_normal", true)
	return sm

# Does this card texture actually carry transparency? True for a PNG card (Hotaru's characters), false for the fumi
# pack's JPEG cards. It has to be detect_alpha() == ALPHA_BLEND and not "has an alpha channel": the importer gives a
# JPEG texture an opaque alpha channel on decompression, so any weaker test sends fumi down the texture-alpha path and
# cuts the face away. A texture we cannot read an image from also falls back to luminance, which is what fumi needs.
func _has_alpha(tex: Texture2D) -> bool:
	if tex == null: return false
	var img := tex.get_image()
	if img == null: return false
	return img.detect_alpha() == Image.ALPHA_BLEND

func setup(scale_factor: float = 1.12) -> bool:
	var ps = load(MODEL)
	if ps == null: return false
	var hold := Node3D.new(); add_child(hold)
	hold.rotation_degrees.y = 180.0; hold.scale = Vector3.ONE * scale_factor
	var inst: Node3D = ps.instantiate(); hold.add_child(inst)
	sk = inst.find_child("Skeleton3D", true, false)
	if sk == null: return false
	for k in BONES:
		var bi := sk.find_bone(BONES[k])
		if bi < 0: return false
		idx[k] = bi; rest[k] = sk.get_bone_rest(bi).basis.get_rotation_quaternion()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null: continue
			var rn := mat.resource_name
			if rn.find("_SKIN") >= 0 or rn.find("_CLOTH") >= 0:
				m.set_surface_override_material(i, _lit(mat, Color.WHITE, false))
			elif rn.find("_HAIR") >= 0:
				m.set_surface_override_material(i, _lit(mat, HAIR_TINT, false))
			elif rn.find("_FACE") >= 0 and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture != null:
				# (a transparent face surface with no texture would sample white, which the card shader reads as "empty" and
				# would cut the whole card away, so those keep the pack's own material)
				if _card_sh == null: _card_sh = Shader.new(); _card_sh.code = CARD_SHADER
				var sm := ShaderMaterial.new(); sm.shader = _card_sh
				sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
				sm.set_shader_parameter("albedo_color", mat.albedo_color)
				# the brow strokes are mid-grey while the lash and eyeline are near black, so one threshold for both
				# either loses the brows or drags the lash card's white background back in
				sm.set_shader_parameter("empty", 0.92 if rn.find("Brow") >= 0 else 0.6)
				sm.set_shader_parameter("use_tex_alpha", _has_alpha(mat.albedo_texture))
				m.set_surface_override_material(i, sm)
			elif rn.find("_EYE") >= 0 or rn.find("_FACE") >= 0:
				# VRoid packs bake a mask into the vertex colours and the eye, lash and brow meshes carry black there, so
				# with vertex colour as albedo the eyes render as two black holes. Their own texture is the albedo they
				# want; transparency (iris scissor) is left exactly as the pack set it.
				var m3 := mat.duplicate() as BaseMaterial3D
				m3.vertex_color_use_as_albedo = false
				m.set_surface_override_material(i, m3)
	_pose(0.0)
	return true

# speed in m/s, called every physics frame by the player
func animate(speed: float, dt: float) -> void:
	if sk == null: return
	var target := clampf(speed / 5.0, 0.0, 1.0)
	amp = move_toward(amp, target, dt * 6.0)
	phase += dt * (4.0 + speed * 1.6) * (1.0 if amp > 0.02 else 0.0)
	_pose(sin(phase) * 0.7 * amp)

func _pose(s: float) -> void:
	for k in BONES:
		var q: Quaternion = rest[k]
		if k.begins_with("arm"):
			var dir := 1.0 if k == "arml" else -1.0
			q = q * Quaternion(Vector3(0, 0, 1), ARM_DOWN[k]) * Quaternion(Vector3(1, 0, 0), -s * dir * 0.8)
		else:
			q = q * Quaternion(Vector3(1, 0, 0), s * (1.0 if k == "legl" else -1.0))
		sk.set_bone_pose_rotation(idx[k], q)
