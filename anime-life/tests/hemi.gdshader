shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 sky_color : source_color = vec4(0.98, 0.94, 0.86, 1.0);
uniform vec4 ground_color : source_color = vec4(0.46, 0.40, 0.34, 1.0);
uniform float fill = 0.50;

void fragment() {
	ALBEDO = COLOR.rgb * 0.8;
	float h = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	// hemisphere fill as light, not as colour: it lands on the surface whatever its albedo,
	// so an up-facing face above the only light in the room still reads as wood.
	EMISSION = mix(ground_color.rgb, sky_color.rgb, h) * fill * (0.45 + 0.55 * COLOR.rgb);
}
