// CEL SHADING. A stepped ramp instead of a smooth falloff: the surface is either in the lit band or the shade band,
// and the boundary is a narrow smoothstep rather than a gradient. That boundary is what reads as anime; the polygon
// count does not change.
//
// It is applied by world/cel.gd as a material override built from each surface's EXISTING StandardMaterial3D, so the
// albedo colour, the albedo texture and the district's vertex-colour paint all survive. Anything already carrying a
// custom shader (the #595 ground shader) and anything transparent is left alone by the applier, not by this file.
//
// Ambient and the sky still come from the Environment: this shader only replaces what a LIGHT contributes.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform bool use_vertex_color = true;

// THE RAMP. Two bands, with the boundary sitting where a normal-to-light dot of 0.35 falls. band_shade is how much
// light a surface in shadow receives (not zero: a hard black shadow on a bright street reads as a hole).
uniform float band_shade : hint_range(0.0, 1.0) = 0.42;
uniform float band_lit : hint_range(0.0, 1.0) = 1.0;
uniform float ramp_at : hint_range(-1.0, 1.0) = 0.30;
uniform float ramp_softness : hint_range(0.001, 0.5) = 0.04;

void fragment() {
	vec3 c = albedo.rgb;
	if (has_tex) c *= texture(albedo_tex, UV).rgb;
	if (use_vertex_color) c *= COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(normalize(NORMAL), normalize(LIGHT));
	float t = smoothstep(ramp_at - ramp_softness, ramp_at + ramp_softness, ndl);
	float band = mix(band_shade, band_lit, t);
	// /PI matches the renderer's own Lambert term; without it every surface gains a factor of pi and the street blows
	// out to near-white, which is exactly what the first Vulkan frame did.
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band / PI;
}
