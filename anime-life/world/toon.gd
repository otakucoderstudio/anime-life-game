extends RefCounted
# The three-band toon ramp, in one place so props and characters cannot drift apart.
#
# The rule for which surfaces get it is the one actors/character.gd uses and the one Hotaru was told: the look is
# chosen by TRANSPARENCY STATE, never by material name. An opaque surface with a texture or vertex colours gets this
# ramp; a cut-out or blended surface is left to the card shader in character.gd, because a VRoid face and a prop atlas
# are not the same problem. A surface with neither a texture nor vertex colours is skipped and keeps what it came with.
#
# This is the same shader source as character.gd LIT_SHADER, copied rather than referenced: character.gd keeps it as a
# const on a script that is loaded per body, and a prop should not have to instantiate a character to get a material.
const SHADER := """shader_type spatial;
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

static var _sh: Shader

# Applies the ramp to every opaque surface of every mesh under `n`. Returns how many surfaces it took, so a caller can
# tell "nothing to do" from "nothing matched".
static func apply(n: Node, tint: Color = Color(1, 1, 1)) -> int:
	var took := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null: continue
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue   # cards keep their own path
			var has_tex := mat.albedo_texture != null
			if not has_tex and not mat.vertex_color_use_as_albedo: continue
			if _sh == null: _sh = Shader.new(); _sh.code = SHADER
			var sm := ShaderMaterial.new(); sm.shader = _sh
			if has_tex: sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
			sm.set_shader_parameter("has_tex", has_tex)
			sm.set_shader_parameter("use_vcol", mat.vertex_color_use_as_albedo)
			sm.set_shader_parameter("albedo_color", mat.albedo_color * tint)
			m.set_surface_override_material(i, sm)
			took += 1
	return took
