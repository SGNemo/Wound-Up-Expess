shader_type spatial;
// Lichtstrahl eines Suchscheinwerfers: am Rand und nach oben dünner.
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec3 farbe : source_color = vec3(1.0, 0.86, 0.6);

void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	ALBEDO = farbe * rim * pow(1.0 - clamp(1.0 - UV.y * 2.0, 0.0, 1.0), 1.4) * 0.16;
}
