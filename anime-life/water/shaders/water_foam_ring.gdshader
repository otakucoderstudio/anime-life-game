shader_type spatial;
// Foam ring decal for piers, hulls and posts. Put a PlaneMesh (flat quad) at water level +0.01 under the object,
// scale it to object size + margin, set half_size to the object's half extents in metres (x,z of the quad scale).
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec2 half_size = vec2(1.2, 3.5);   // object half extents (m)
uniform float ring_width = 1.6;            // foam reach beyond the object (m)
uniform float corner = 0.6;                // rounding radius (m)
uniform vec3 foam_color : source_color = vec3(0.96, 1.0, 1.0);
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float speed = 0.12;
varying vec2 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 p = (UV - 0.5) * (half_size * 2.0 + vec2(ring_width * 2.0));
	vec2 q = abs(p) - (half_size - vec2(corner));
	float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;   // signed distance to object
	float t = clamp(dist / ring_width, 0.0, 1.0);
	float n = texture(foam_tex, wp / 6.0 + vec2(TIME * speed, -TIME * speed * 0.7)).r;
	float pulse = 0.5 + 0.5 * sin(TIME * 1.6 - dist * 3.0);
	float a = (1.0 - smoothstep(0.0, 1.0, t)) * step(0.0, dist + 0.15);
	a *= smoothstep(0.15, 0.4, n + 0.25 * pulse + (1.0 - t) * 0.35);
	ALBEDO = foam_color; ALPHA = a;
}
