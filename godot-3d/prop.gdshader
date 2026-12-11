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
varying vec3 lp;
void vertex(){ up = normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz).y; wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; lp = VERTEX; }
uniform vec4 shade_color : source_color = vec4(0.6,0.54,0.76,1.0);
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
	// calmer palette: pull saturation down, keep the light accents
	float lum = dot(c, vec3(0.3,0.59,0.11));
	c = mix(vec3(lum), c, (COLOR.a >= 0.25 && COLOR.a < 0.75) ? 0.95 : 0.78);
	// keep the brightest whites from blowing out in daylight
	c *= 1.0 - 0.16*smoothstep(0.7,1.0,dot(c, vec3(0.3,0.59,0.11)));
	// paper grain
	c *= 0.965 + 0.07*h21(floor(lp.xz*9.0)+floor(lp.y*9.0));
	ALBEDO = c;
}
void light(){
	float d = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	float s = smoothstep(0.34, 0.40, d);
	vec3 c = mix(ALBEDO * shade_color.rgb, ALBEDO, s);
	DIFFUSE_LIGHT += c * LIGHT_COLOR / PI * ATTENUATION;
}
