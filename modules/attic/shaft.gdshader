shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lichtbahn im Staub: an den Rändern weich, oben hell, zum Boden hin verblasst.
uniform vec3 color : source_color = vec3(0.42, 0.56, 0.9);
uniform float power = 0.13;

void fragment() {
	float edge = smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.5, UV.x);
	float along = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.35, 1.0, UV.y));
	ALBEDO = color * power * edge * (0.25 + 0.75 * along);
	ALBEDO *= 1.0 - smoothstep(0.9, 1.0, UV.y);
}
