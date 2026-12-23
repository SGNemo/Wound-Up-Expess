shader_type spatial;
// Dunkler Teich: kleine Wellen, spiegelt Lampen und Himmel.
void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec2 slope = vec2(cos(p.x * 2.1 + TIME * 0.9) + 0.6 * cos(p.x * 4.3 + p.y * 3.1 - TIME * 1.4), cos(p.y * 2.6 - TIME * 0.7) + 0.6 * cos(p.y * 5.1 - p.x * 2.3 + TIME * 1.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x * 0.035, 1.0, slope.y * 0.035)), 0.0)).xyz);
	ALBEDO = vec3(0.01, 0.03, 0.035);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	ALPHA = 0.86;
}
