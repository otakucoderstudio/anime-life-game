shader_type spatial;
render_mode cull_disabled, specular_disabled, unshaded;
// The interior lighting model, and the shader the bake is written for.
// AO lives in COLOR.a and attenuates ONLY the fill. It never touches the albedo and never touches the key.
// Clamps are on the final value, against the lit albedo.
//
// COLOR_0 is linear by the glTF spec and the importer hands it over linear, so there is no srgb_to_linear here:
// the conversion happened exactly once, in the bake. tests/comp.gdshader is the frozen copy this model was
// measured with on the night it was chosen; this file is the one the game reads.

uniform vec4 key_color : source_color = vec4(1.0, 0.96, 0.90, 1.0);
uniform vec3 key_dir = vec3(0.30, 0.90, 0.32);
// PROVISIONAL, ALL OF THEM. key_dir, key_energy, fill, sky_color and ground_color were picked by eye against flat
// grey albedo, which is not what this room is going to look like. Do not tune them further until the materials
// are real: a number chosen against grey is not a decision, it is a placeholder, and it will be wrong the moment
// the albedo stops being grey. The shape of the key through the well opening is a separate question and is not
// settled by these values.
uniform float key_energy = 1.00;
uniform vec4 sky_color : source_color = vec4(0.98, 0.94, 0.86, 1.0);
uniform vec4 ground_color : source_color = vec4(0.62, 0.52, 0.42, 1.0);
uniform float fill = 1.30;
uniform float ao_floor = 0.40;
uniform float ao_fill_min = 0.55;
uniform float ao_force = -1.0;

void fragment() {
	vec3 albedo = COLOR.rgb * 0.8;
	float ao = ao_force < 0.0 ? clamp(COLOR.a, ao_floor, 1.0) : ao_force;
	float ndl = max(dot(normalize(NORMAL), normalize(key_dir)), 0.0);
	float h = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 key = key_color.rgb * key_energy * ndl;
	// AO can only take the fill down to ao_fill_min, so a large flat surface keeps most of it
	float ao_fill = mix(ao_fill_min, 1.0, ao);
	vec3 amb = mix(ground_color.rgb, sky_color.rgb, h) * fill * ao_fill;
	vec3 lit = albedo * (key + amb);
	vec3 hi = albedo;
	vec3 lo = albedo * ao_floor;
	// unshaded: ALBEDO is the output, EMISSION is not added
	ALBEDO = clamp(lit, min(lo, hi), max(lo, hi));
}
