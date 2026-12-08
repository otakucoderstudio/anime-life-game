shader_type spatial;
render_mode cull_disabled, specular_disabled, unshaded;
// The interior lighting model, and the shader the bake is written for.
// AO lives in COLOR.a and attenuates ONLY the fill. It never touches the albedo and never touches the key.
// Clamps are on the final value, against the lit albedo.
//
// COLOR_0 is linear by the glTF spec and the importer hands it over linear, so there is no srgb_to_linear here:
// the conversion happened exactly once, in the bake. tests/comp.gdshader is the frozen copy this model was
// measured with on the night it was chosen; this file is the one the game reads.

// MEASURED, NOT PICKED. With the ceiling lifted the model's own response was visible for the first time: against the
// unbaked reference the unoccluded median came out 1.261 in red, 1.067 in green and 1.000 in blue, so the light was 26
// percent too hot in red and 7 percent in green and exact in blue. These three colours are the old placeholders divided
// by that measured ratio, applied in linear light: source_color uniforms are converted from sRGB on import, so the
// factors are (1/1.261)^(1/2.2) = 0.900, (1/1.067)^(1/2.2) = 0.971 and 1.000, not 0.793 and 0.937.
uniform vec4 key_color : source_color = vec4(0.900, 0.932, 0.900, 1.0);
uniform vec3 key_dir = vec3(0.30, 0.90, 0.32);
// PROVISIONAL, ALL OF THEM. key_dir, key_energy, fill, sky_color and ground_color were picked by eye against flat
// grey albedo, which is not what this room is going to look like. Do not tune them further until the materials
// are real: a number chosen against grey is not a decision, it is a placeholder, and it will be wrong the moment
// the albedo stops being grey. The shape of the key through the well opening is a separate question and is not
// settled by these values.
uniform float key_energy = 1.00;
uniform vec4 sky_color : source_color = vec4(0.882, 0.913, 0.860, 1.0);
uniform vec4 ground_color : source_color = vec4(0.558, 0.505, 0.420, 1.0);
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
	vec3 lo = albedo * ao_floor;
	// NO CEILING AT ALBEDO. It used to be hi = albedo, and measured on H1 v21 that clamp was binding on 84.0 percent of
	// the frame (111,002 of 132,105 sampled pixels equal to an albedo-only pass within 2 of 255). A lit surface is
	// brighter than its reflectance, so a ceiling at albedo forbids every highlight and every light falloff: four fifths
	// of the room was rendering as a colour pass, which is why it read flat. It was a blowout guard, so it is replaced by
	// one that does that job without flattening: a soft knee above 0.80 that approaches 1.0 and never reaches it, so a
	// highlight survives as a highlight instead of hard-clipping to white. There is no tonemapper in this path, so this
	// shader is the only place it can happen.
	vec3 knee_v = vec3(0.80);
	vec3 over = max(lit - knee_v, vec3(0.0));
	vec3 soft = knee_v + (1.0 - knee_v) * (vec3(1.0) - exp(-over / (1.0 - knee_v)));
	vec3 outv = mix(lit, soft, step(knee_v, lit));
	// the floor is untouched for now and is measured the same way before it is changed
	ALBEDO = max(outv, lo);
}
