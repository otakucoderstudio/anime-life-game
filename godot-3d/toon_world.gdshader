shader_type spatial;
render_mode cull_back;
// World-space projected tiling texture (roads, sidewalks, walls). No UVs needed.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nml : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_nml = false;
uniform float tile_m = 4.0;   // metres per texture repeat
uniform vec4 tint : source_color = vec4(1.0);
uniform float bands = 3.0;
uniform vec4 shade_color : source_color = vec4(0.52,0.42,0.74,1.0);
varying vec3 wpos;
varying vec3 wnrm;
void vertex(){
	wpos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL,0.0)).xyz);
}
void fragment(){
	vec3 an = abs(wnrm);
	vec2 uv = wpos.xz;
	if (an.x > an.y && an.x > an.z) uv = wpos.zy;
	else if (an.z > an.y) uv = wpos.xy;
	uv /= tile_m;
	ALBEDO = texture(tex, uv).rgb * tint.rgb;
	if (use_nml) { NORMAL_MAP = texture(nml, uv).rgb; NORMAL_MAP_DEPTH = 0.8; }
}
void light(){
	float d = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	float s = floor(d * bands + 0.3) / bands;
	s = smoothstep(0.30, 0.36, s);
	vec3 c = mix(ALBEDO * shade_color.rgb, ALBEDO, s);
	DIFFUSE_LIGHT += c * LIGHT_COLOR / PI * ATTENUATION;
}
