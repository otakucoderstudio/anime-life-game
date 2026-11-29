shader_type spatial;
render_mode cull_front, unshaded;
uniform float thickness = 0.03;
void vertex(){ VERTEX += NORMAL * thickness * 0.55; }
void fragment(){ ALBEDO = vec3(0.24,0.15,0.16); }
