shader_type spatial;
render_mode cull_disabled, specular_disabled, unshaded;
// The interior lighting model, and the shader the bake is written for.
// AO lives in COLOR.a and attenuates ONLY the fill. It never touches the albedo and never touches the key.
// Clamps are on the final value, against the lit albedo.
//
// COLOR_0 IS NOT CONVERTED ANYWHERE IN THIS PATH, AND IT DOES NOT HOLD LINEAR VALUES TODAY. The glTF spec calls
// COLOR_0 linear, but her writer puts the 8-bit sRGB palette in verbatim: 84,60,41 arrives as 0.329412, 0.235294,
// 0.160784, and the linear value of that triple, 0.0889, 0.0468, 0.0222, appears on no vertex in any of the four
// interiors. tools/bake_interior_ao.gd copies rgb through untouched and writes only alpha, so the bake is not where
// a conversion happens either. This shader therefore uses sRGB numbers as if they were linear, and the rooms render
// about one decode light: 84 shows as roughly 155. NO CONVERSION IS ADDED HERE. The fix belongs on the writer's
// side, where the palette is converted once and this path and the plain StandardMaterial3D path then agree. An
// earlier version of this comment said the conversion happened exactly once, in the bake; it does not, and the
// numbers above are why. tests/comp.gdshader is the frozen copy this model was measured with on the night it was
// chosen and still carries the old sentence; this file is the one the game reads.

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
uniform float key_energy = 3.20;
// THE KEY COMES THROUGH THE WELL OPENING, not from nowhere. Until now the key term was a plain n dot l with no
// occluder, which is why the room read as a flat box: every surface got the same directional light whether or not it
// could see the sky. The well is a real hole in the level-1 floor at x 0.95..2.75, z -1.20..1.80 (the spec's
// level_openings row, y 3.38), so the key is masked by it: a fragment is lit only if the ray back toward the sun
// passes through that rectangle. Everything outside the parallelogram the well throws is fill only, which is what
// gives the room a bright patch and a shadowed rest instead of an even wash. The mask is geometric and exact for the
// opening; it does not yet occlude against the stair, so the stair's own shadow on the floor is not in this pass.
uniform vec3 sun_dir = vec3(0.34, 0.78, 0.52);
uniform vec2 well_x = vec2(0.95, 2.75);
uniform vec2 well_z = vec2(-1.20, 1.80);
uniform float well_y = 3.38;
// 0.05, DOWN FROM 0.12, AND NOT TO HIDE A STRIP. A service strip on et_house_1_sand_shed whose inner face sits
// 5.26 cm outside the opening's x_max read as a lit stripe because the 12 cm penumbra reached past it; the strip is what
// revealed that a 12 cm edge is too wide for openings this size, it is not what picks this number. Any width under
// 5.26 cm removes that fringe, so the value is chosen for the opening edge, not for the one wall that showed it.
// Measured cost of the change, at ca5a973 -> 092a479, three fixed cameras before and after: the floor the well was
// written to light moves by a mean of -1.46 (1.1 percent) over x 380..700, y 520..575; H2's well, same relative camera,
// moves by a mean of 0.914 per pixel with 4.91 percent of non-UI samples changing by more than 2 and a worst case of
// 227 levels where a dark surface turns white. Neither is zero and both are stated rather than smoothed over.
uniform float well_soft = 0.05;
// THE STAIR CASTS A SHADOW, ONE BOX PER TREAD. The well mask alone lets the key run under the stair, because it knows
// the opening and not the geometry between the opening and the floor. Fourteen tread blocks and the landing, each
// measured on H1 v21 by tools/closure_check.py (the bound of the geometry under each walk row), so the shadow edge is
// stepped the way the stair is stepped and not the edge of one block. A ray back toward the sun that meets any of them
// before the well plane is shadowed. If the stair moves, these bounds move with it: they are the mesh's, not the spec's.
const int OCC_N = 15;
const vec3 OCC_MIN[15] = {vec3(0.95, 0.20, 1.50), vec3(0.95, 0.40, 1.20), vec3(0.95, 0.59, 0.90), vec3(0.95, 0.79, 0.60), vec3(0.95, 0.98, 0.30), vec3(0.95, 1.17, 0.00), vec3(0.95, 1.37, -0.30), vec3(1.85, 1.76, -0.30), vec3(1.85, 1.96, 0.00), vec3(1.85, 2.15, 0.30), vec3(1.85, 2.35, 0.60), vec3(1.85, 2.54, 0.90), vec3(1.85, 2.73, 1.20), vec3(1.85, 2.93, 1.50), vec3(0.95, 0.26, -1.20)};
const vec3 OCC_MAX[15] = {vec3(1.85, 0.46, 1.80), vec3(1.85, 0.65, 1.50), vec3(1.85, 0.85, 1.20), vec3(1.85, 1.04, 0.90), vec3(1.85, 1.24, 0.60), vec3(1.85, 1.43, 0.30), vec3(1.85, 1.62, 0.00), vec3(2.75, 2.02, 0.00), vec3(2.75, 2.21, 0.30), vec3(2.75, 2.40, 0.60), vec3(2.75, 2.60, 0.90), vec3(2.75, 2.80, 1.20), vec3(2.75, 2.99, 1.50), vec3(2.75, 3.18, 1.80), vec3(2.75, 1.82, -0.30)};
varying vec3 v_local;

bool hits_box(vec3 o, vec3 d, vec3 bmin, vec3 bmax, float tmax) {
	vec3 inv = 1.0 / d;
	vec3 t0 = (bmin - o) * inv;
	vec3 t1 = (bmax - o) * inv;
	vec3 tn = min(t0, t1);
	vec3 tf = max(t0, t1);
	float tenter = max(max(tn.x, tn.y), tn.z);
	float texit = min(min(tf.x, tf.y), tf.z);
	return texit > max(tenter, 0.02) && tenter < tmax;
}

float well_mask(vec3 p) {
	vec3 L = normalize(sun_dir);
	if (L.y <= 0.001) return 1.0;
	float s = (well_y - p.y) / L.y;
	// s is the distance back to the well plane, so at s = 0 a fragment is AT the plane and not infinitely far from it.
	// This used to return 1.0 for every s <= 0.0, which snapped everything at or above the plane to full key: the
	// level-1 floor is at exactly well_y, so the well never shaped the light on the floor it was written for, and every
	// surface above the opening was fully lit with no occluder. Clamping s at zero makes the mask continuous through
	// the plane: below it the projection onto the plane, at and above it the fragment's own position. Nothing else in
	// the model changes - the key still has no occlusion term and the well is still one rectangle.
	if (s < 0.0) s = 0.0;
	for (int i = 0; i < OCC_N; i++) {
		if (hits_box(p, L, OCC_MIN[i], OCC_MAX[i], s)) return 0.0;
	}
	vec3 q = p + L * s;
	float mx = smoothstep(well_x.x - well_soft, well_x.x + well_soft, q.x) * (1.0 - smoothstep(well_x.y - well_soft, well_x.y + well_soft, q.x));
	float mz = smoothstep(well_z.x - well_soft, well_z.x + well_soft, q.z) * (1.0 - smoothstep(well_z.y - well_soft, well_z.y + well_soft, q.z));
	return mx * mz;
}
uniform vec4 sky_color : source_color = vec4(0.882, 0.913, 0.860, 1.0);
uniform vec4 ground_color : source_color = vec4(0.558, 0.505, 0.420, 1.0);
uniform float fill = 1.30;
uniform float ao_floor = 0.40;
uniform float ao_fill_min = 0.55;
uniform float ao_force = -1.0;
// THE SWITCH DARKENS THE ROOM HERE, BECAUSE NOTHING ELSE CAN. This shader is unshaded: its output is the whole picture,
// so switching the OmniLight3Ds off changes nothing on a wall, a floor or a ceiling. The room's own surfaces therefore
// take the switch as a multiplier on their final colour, and the things that are not the room - the street photograph in
// the doorway and the sky in the windows - are other materials and stay bright, which is right: daylight outside does
// not go out because someone flipped a switch indoors. 0.0 is black and would read as a power cut in a sealed box, so
// the value is chosen by looking at a frame, not by arithmetic.
uniform float room_dark = 1.0;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec3 albedo = COLOR.rgb * 0.8;
	float ao = ao_force < 0.0 ? clamp(COLOR.a, ao_floor, 1.0) : ao_force;
	float ndl = max(dot(normalize(NORMAL), normalize(key_dir)), 0.0);
	float h = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 key = key_color.rgb * key_energy * ndl * well_mask(v_local);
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
	ALBEDO = max(outv, lo) * room_dark;
}
