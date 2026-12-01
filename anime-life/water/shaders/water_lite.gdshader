shader_type spatial;
// Anime Life water, LITE fallback (r4: varied shore foam). No vertex animation, 1 texture fetch, no normals, no reflection maths.
// Vertex COLOR.r = depth (0 shore, 1 deep).
render_mode unshaded, cull_back, blend_mix, depth_draw_always;

global uniform float night;

uniform vec3 shallow_color : source_color = vec3(0.30, 0.84, 0.80);
uniform vec3 deep_color    : source_color = vec3(0.05, 0.26, 0.62);
uniform vec3 highlight_color : source_color = vec3(0.80, 0.94, 1.0);
uniform vec3 foam_color : source_color = vec3(0.96, 1.0, 1.0);
uniform sampler2D lite_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile_size = 34.0;
uniform vec2 flow = vec2(0.018, 0.011);
uniform float foam_width = 0.14;
uniform float alpha_shallow = 0.6;
uniform float alpha_deep = 0.95;
uniform vec3 sky_tint : source_color = vec3(0.70, 0.88, 1.0);
uniform float sky_amount = 0.12;
uniform vec3 night_tint : source_color = vec3(0.30, 0.38, 0.70);

varying vec3 wpos;
varying float vdepth;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vdepth = COLOR.r;
}

void fragment() {
	vec4 t = texture(lite_tex, wpos.xz / tile_size + flow * TIME);
	vec3 col = mix(shallow_color, deep_color, smoothstep(0.0, 0.8, vdepth));
	col = mix(col, highlight_color, smoothstep(0.84, 0.9, t.r) * 0.4);
	col = mix(col, col * 1.18 + vec3(0.03, 0.05, 0.05), smoothstep(0.55, 0.9, t.r) * 0.35);   // soft ripple shading
	col = mix(col, sky_tint, clamp((1.0 - abs(dot(normalize(VIEW), normalize(NORMAL)))) * sky_amount * 1.6, 0.0, 0.25));
	float fw = foam_width * (0.7 + 0.8 * clamp(t.b + 0.5 * sin(wpos.x * 0.07 + wpos.z * 0.05), 0.0, 1.0));   // r4: width varies along the shore, no extra fetch
	float band = 1.0 - smoothstep(fw * 0.4, fw, vdepth);
	float foam = max(smoothstep(0.45 + 0.1 * (t.b - 0.5), 0.58 + 0.1 * (t.b - 0.5), t.g) * band, 1.0 - smoothstep(0.0, fw * 0.3, vdepth));
	col = mix(col, foam_color, clamp(foam, 0.0, 1.0));
	col = mix(col, col * night_tint * 1.3, night * 0.65);
	ALBEDO = col;
	ALPHA = clamp(mix(alpha_shallow, alpha_deep, smoothstep(0.0, 0.8, vdepth)) + foam * 0.5, 0.0, 1.0);
}
