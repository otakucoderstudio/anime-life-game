shader_type spatial;
render_mode cull_back;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 accent : source_color = vec3(1.0);
global uniform float snow;
global uniform float night;
uniform float glow = 0.0;
uniform float bands = 3.0;
varying float up;
varying vec3 wp;
// --- foliage wind sway (opt-in): set sway > 0 on the material. Moves only accent parts (COLOR.a 0.25..0.75),
// more the higher they are on the prop, so trunks/solid parts stay still. Vertex-only: no extra textures.
uniform float sway = 0.0;          // metres of max displacement at the crown top (try 0.12)
uniform float sway_speed = 1.2;
uniform float sway_height = 6.0;   // prop height in metres used to normalise the weight
void vertex(){
	vec3 v = VERTEX;
	if(sway > 0.0 && COLOR.a >= 0.25 && COLOR.a < 0.75){
		vec3 w0 = (MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
		float k = clamp(VERTEX.y / sway_height, 0.0, 1.0); k *= k;
		float ph = w0.x*0.7 + w0.z*0.5;
		float t = TIME*sway_speed;
		v.x += (sin(t+ph) + 0.5*sin(t*2.3+VERTEX.z*1.7+ph)) * sway * k;
		v.z += (cos(t*0.8+ph) * 0.6 + 0.3*sin(t*1.9+VERTEX.x*1.5)) * sway * k;
		v.y += sin(t*1.7+VERTEX.x*2.0+ph) * sway * 0.25 * k;
	}
	up = normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz).y; wp = (MODEL_MATRIX*vec4(v,1.0)).xyz;
	VERTEX = v;
}
uniform vec4 shade_color : source_color = vec4(0.52,0.42,0.74,1.0);
float h21(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(h21(i),h21(i+vec2(1,0)),f.x), mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x), f.y); }
void fragment(){
	vec3 c = COLOR.rgb;
	if(COLOR.a < 0.25){ c *= tint;
		float hl = smoothstep(0.0,0.06,abs(fract(wp.y/1.1)-0.5)*2.0-0.9)*0.0;
		float line = step(0.94,fract(wp.y/1.1));
		float cell = step(0.97,fract((wp.x+wp.z)/1.6));
		float n = fract(sin(dot(floor(vec2((wp.x+wp.z)/0.55,wp.y/0.37)),vec2(12.9898,78.233)))*43758.5453);
		c *= 1.0 - line*0.10 - cell*0.05 - n*0.045*(1.0-up*up); }
	else if(COLOR.a < 0.75){ c *= accent; EMISSION = c*night*0.9*glow; }
	else if(accent.r>0.9 && accent.g<0.6 && tint.r<0.75){ c *= accent; }
	float wall = 1.0 - smoothstep(0.3,0.7,abs(up));
	float broad = vn(vec2(wp.x+wp.z, wp.y)*0.22);
	float fine = vn(vec2(wp.x+wp.z, wp.y)*1.7);
	c *= 0.9 + 0.14*broad + 0.05*fine;
	float fl = fract(wp.y/3.3);
	float ledge = smoothstep(0.0,0.03,fl)*(1.0-smoothstep(0.05,0.09,fl));
	c *= 1.0 - wall*ledge*0.22;
	c *= 1.0 + wall*smoothstep(0.09,0.13,fl)*(1.0-smoothstep(0.13,0.17,fl))*0.0;
	c *= mix(1.0, mix(0.78,1.0,smoothstep(0.0,3.0,wp.y)), wall);
	if(COLOR.a >= 0.25 && COLOR.a < 0.75){
		float g = smoothstep(0.0,14.0,wp.y);
		c = mix(c, vec3(1.0,0.78,0.66)*c*1.6, g*0.35);
		float streak = smoothstep(0.55,0.6,fract((wp.x+wp.z)*0.35+wp.y*0.5));
		c += vec3(0.12,0.1,0.1)*streak*(1.0-night);
	}
	c = mix(c, vec3(0.95,0.97,1.0), snow*smoothstep(0.6,0.85,up)*0.9);
	ALBEDO = c;
}
void light(){
	float d = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	float s = smoothstep(0.34, 0.40, d);
	vec3 c = mix(ALBEDO * shade_color.rgb, ALBEDO, s);
	DIFFUSE_LIGHT += c * LIGHT_COLOR / PI * ATTENUATION;
}
