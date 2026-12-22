shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lichtkegel unter den Lampen, wie er im Qualm stehen bleibt.
uniform vec3 color : source_color = vec3(1.0, 0.7, 0.42);
uniform float power = 0.2;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	float down = clamp(1.0 - UV.y * 1.95, 0.0, 1.0);
	ALBEDO = color * power * edge * down * sqrt(down);
}
