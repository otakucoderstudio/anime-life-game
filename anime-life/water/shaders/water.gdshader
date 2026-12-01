shader_type spatial;
// Anime Life water, FULL (r4: calmer grazing reflection, varied shore foam). Godot 4.3, GL Compatibility. Opaque, unshaded (own toon lighting).
// Vertex COLOR.r = depth: 0 at shore, 1 in deep water. (The water tile GLB carries it.)
render_mode unshaded, cull_back, blend_mix, depth_draw_always;

global uniform float night;

group_uniforms colour;
uniform vec3 shallow_color : source_color = vec3(0.36, 0.86, 0.80);
uniform vec3 mid_color     : source_color = vec3(0.14, 0.66, 0.82);
uniform vec3 deep_color    : source_color = vec3(0.06, 0.32, 0.62);
uniform float depth_curve = 0.8;     // <1 widens the shallow band
group_uniforms sky;
uniform vec3 sky_horizon : source_color = vec3(0.80, 0.92, 1.00);
uniform vec3 sky_zenith  : source_color = vec3(0.42, 0.66, 0.98);
uniform float fresnel_power = 3.0;
uniform float reflect_strength = 0.75;
group_uniforms transparency;
uniform float alpha_shallow = 0.55;  // opacity at the shore (seabed visible). Needs ground/seabed below the water.
uniform float alpha_deep = 0.96;
uniform float alpha_curve = 0.6;
group_uniforms seabed_tint;
uniform float caustic_strength = 0.28;  // fake refraction look: bright caustic lines on the shallow seabed (no screen texture)
uniform float caustic_scale = 5.0;
uniform float absorb = 0.35;           // darkens/saturates the colour with depth (light absorption)
group_uniforms waves;
uniform sampler2D normal_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile_size = 22.0;      // metres per texture repeat
uniform vec2 flow_a = vec2(0.020, 0.012);
uniform vec2 flow_b = vec2(-0.013, 0.017);
uniform float normal_strength = 0.55;
uniform float wave_height = 0.06;    // vertex swell in m, 0 = flat
uniform float wave_speed = 0.8;
group_uniforms sun;
uniform vec3 sun_dir = vec3(-0.4, -0.7, -0.6);  // direction light travels, world space
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.80);
uniform float glint_threshold = 0.965;
uniform float glint_soft = 0.012;
group_uniforms foam;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 foam_color : source_color = vec3(0.96, 1.0, 1.0);
uniform float foam_width = 0.16;     // in depth units (COLOR.r)
uniform float foam_speed = 0.05;
uniform bool foam_layer2 = true;      // r4.1: set false to skip the second foam layer (saves 1 texture fetch per pixel, quality-tier switch)
uniform float foam_cut = 0.55;
group_uniforms night_look;
uniform vec3 night_tint : source_color = vec3(0.30, 0.38, 0.70);
uniform float night_amount = 0.65;

varying vec3 wpos;
varying float vdepth;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w;
	vdepth = COLOR.r;
	float s = sin(w.x * 0.35 + TIME * wave_speed) * cos(w.z * 0.29 - TIME * wave_speed * 0.8);
	VERTEX.y += s * wave_height * smoothstep(0.05, 0.5, COLOR.r);
}

void fragment() {
	vec2 uv = wpos.xz / tile_size;
	vec3 n1 = texture(normal_tex, uv + flow_a * TIME).rgb * 2.0 - 1.0;
	vec3 n2 = texture(normal_tex, uv * 1.7 + flow_b * TIME).rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3((n1.xy + n2.xy) * normal_strength, 1.0));  // tangent = world XZ, up = +Y
	vec3 wn = normalize(vec3(n.x, n.z, n.y));
	vec3 camp = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 vdir = normalize(camp - wpos);

	// depth gradient with slow large-scale variation
	float vary = texture(normal_tex, wpos.xz / 90.0).b * 0.5 - 0.25;
	float d = clamp(pow(clamp(vdepth, 0.0, 1.0), depth_curve) + vary * 0.12, 0.0, 1.0);
	vec3 col = mix(shallow_color, mid_color, smoothstep(0.0, 0.45, d));
	col = mix(col, deep_color, smoothstep(0.35, 1.0, d));

	// fake refraction depth tint: caustics on shallow seabed, wobble from the wave normal, absorption with depth
	vec2 cuv = wpos.xz / caustic_scale + n.xy * 0.25;
	float c1 = texture(foam_tex, cuv + vec2(TIME * 0.03, TIME * 0.02)).g;
	float c2 = texture(foam_tex, cuv * 1.3 - vec2(TIME * 0.025, -TIME * 0.03)).g;
	float caust = min(c1, c2) * (1.0 - smoothstep(0.0, 0.55, d));
	col += vec3(0.75, 1.0, 0.95) * caust * caustic_strength;
	col = mix(col, col * col * 1.6, smoothstep(0.3, 1.0, d) * absorb);

	// sky reflection (fresnel). r4: the reflection normal flattens with grazing angle and distance, and the sky gradient comes
	// mostly from the view direction, so the far water stops breaking into white blotches.
	float dist = length(camp - wpos);
	float graze = 1.0 - clamp(vdir.y, 0.0, 1.0);
	float nflat = clamp(0.45 * (1.0 - 0.8 * graze) / (1.0 + dist * 0.015), 0.04, 0.45);
	vec3 wn_r = normalize(mix(vec3(0.0, 1.0, 0.0), wn, nflat));
	float f = pow(1.0 - clamp(dot(wn_r, vdir), 0.0, 1.0), fresnel_power);
	f = smoothstep(0.0, 1.0, f);
	vec3 r = reflect(-vdir, wn_r);
	vec3 r_flat = reflect(-vdir, vec3(0.0, 1.0, 0.0));
	float sky_t = clamp(mix(r.y, r_flat.y, 0.6), 0.0, 1.0);
	vec3 sky = mix(sky_horizon, sky_zenith, sky_t);
	float rvar = 0.85 + 0.3 * (texture(normal_tex, wpos.xz / 55.0).b - 0.5);   // very soft large-scale reflectivity variation
	col = mix(col, sky, clamp(f * reflect_strength * rvar + 0.06, 0.0, 1.0));

	// toon sun glint
	vec3 L = normalize(-sun_dir);
	float sp = dot(r, L);
	float glint = smoothstep(glint_threshold, glint_threshold + glint_soft, sp);
	col += sun_color * glint * (1.0 - night);

	// shore foam r4: width, cut and pulse vary along the shore; two foam layers at different scales/directions
	float nv  = texture(normal_tex, wpos.xz / 37.0 + vec2(0.31, 0.17)).b;          // slow variation along the shore
	float nv2 = texture(foam_tex, wpos.xz / 13.0).g;                                // medium
	float fw = foam_width * (0.65 + 0.95 * nv);
	vec2 fuv = wpos.xz / (tile_size * 0.6);
	vec4 ft  = texture(foam_tex, fuv + vec2(TIME * foam_speed, TIME * foam_speed * 0.6));
	vec4 ft2 = vec4(0.0);
	if (foam_layer2) { ft2 = texture(foam_tex, fuv * 2.3 + vec2(-TIME * foam_speed * 0.7, TIME * foam_speed * 0.4) + 0.5); }   // uniform branch: no fetch when off
	float band = 1.0 - smoothstep(fw * 0.4, fw, vdepth);
	float wob = 0.5 + 0.5 * sin(TIME * 1.4 + wpos.x * 0.6 + wpos.z * 0.4 + nv * 9.0);   // phase differs per stretch of shore
	float cut = foam_cut - band * 0.35 - wob * 0.08 + (nv2 - 0.5) * 0.18;
	float cells = max(step(cut, ft.r), foam_layer2 ? step(cut + 0.08, ft2.r) * 0.7 : 0.0);
	float rim = (1.0 - smoothstep(0.0, fw * (0.22 + 0.25 * nv2), vdepth));                // thin edge line with uneven thickness
	float foam = clamp(max(cells * band, rim * (0.75 + 0.25 * wob)), 0.0, 1.0);
	foam = max(foam, step(0.93, ft.g) * 0.25 * smoothstep(0.3, 1.0, vdepth));
	col = mix(col, foam_color * (0.94 + 0.06 * nv2), foam);

	col = mix(col, col * night_tint * 1.3, night * night_amount);
	ALBEDO = col;
	ALPHA = clamp(mix(alpha_shallow, alpha_deep, smoothstep(0.0, 1.0, pow(d, alpha_curve))) + foam * 0.6 + glint, 0.0, 1.0);
}
