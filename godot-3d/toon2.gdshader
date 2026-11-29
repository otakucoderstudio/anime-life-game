shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 shade_color : source_color = vec4(0.62,0.5,0.8,1.0);
uniform float bands = 2.0;
uniform float rim = 0.35;
uniform float scissor = 0.0;
uniform float lift = 1.06;
uniform vec4 sky_tint : source_color = vec4(0.40,0.52,0.80,1.0);
uniform float spec = 0.16;
void fragment(){
	vec4 t = texture(tex, UV);
	if(scissor > 0.0 && t.a < scissor) discard;
	ALBEDO = t.rgb * tint.rgb * lift;
}
void light(){
	float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float s = smoothstep(0.42, 0.50, d);
	float s2 = smoothstep(0.62, 0.70, d);
	vec3 shade = ALBEDO * shade_color.rgb + sky_tint.rgb * 0.10 * clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 mid = mix(shade, ALBEDO, s);
	vec3 c = mix(mid, ALBEDO * 1.12, s2 * 0.6);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 3.0) * smoothstep(-0.15, 0.55, dot(NORMAL, LIGHT));
	vec3 h = normalize(LIGHT + VIEW);
	float sp = smoothstep(0.86, 0.94, dot(NORMAL, h)) * s;
	DIFFUSE_LIGHT += (c + vec3(1.0,0.96,0.9) * fr * rim * 1.5) * LIGHT_COLOR / PI * ATTENUATION;
	SPECULAR_LIGHT += LIGHT_COLOR * sp * spec * ATTENUATION;
}
