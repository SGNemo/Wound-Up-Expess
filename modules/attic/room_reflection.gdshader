shader_type sky;
// Unsichtbarer Himmel: liefert nur die Spiegelung im Blech.
// Ohne TIME, darum wird er ein einziges Mal berechnet.

float patch(vec3 dir, vec3 center, float size, float soft) {
	return smoothstep(cos(size + soft), cos(size), dot(dir, normalize(center)));
}

void sky() {
	vec3 floor_color = vec3(0.13, 0.075, 0.04);
	vec3 wall_color = vec3(0.22, 0.15, 0.10);
	vec3 roof_color = vec3(0.13, 0.085, 0.055);
	vec3 color = mix(floor_color, wall_color, smoothstep(-0.25, 0.1, EYEDIR.y));
	color = mix(color, roof_color, smoothstep(0.35, 0.7, EYEDIR.y));
	// Werte bleiben unter 1: Compatibility schneidet hellere ab.
	color = mix(color, vec3(1.0, 0.82, 0.58), patch(EYEDIR, vec3(0.1, 1.0, 0.25), 0.28, 0.1));
	color = mix(color, vec3(0.95, 0.85, 0.7), patch(EYEDIR, vec3(-1.0, 0.35, 0.1), 0.28, 0.05));
	color = mix(color, vec3(0.45, 0.33, 0.22), patch(EYEDIR, vec3(0.5, 0.45, 1.0), 0.45, 0.35));
	COLOR = color;
}
