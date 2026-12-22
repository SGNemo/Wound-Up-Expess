shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Zifferblatt des Rades: Fächer und Zahlen aus wheel.svg, Rost aus dem Patina-Stapel,
// darüber glühen die Fächer, die gerade zählen. Pol des Bildes = Mitte der Scheibe.

const float POCKETS = 19.0;

uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray surfaces : source_color, repeat_enable, filter_linear_mipmap;
uniform float aged = 1.0;
uniform int sector = 0;
uniform int sector_length = 0;
uniform float sector_heat = 0.0;
uniform int winner = -1;
uniform float winner_heat = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.985) {
		discard;
	}
	float turn = fract(atan(p.x, -p.y) / 6.2831853 + 0.5 / POCKETS) * POCKETS;
	int pocket = int(turn);
	float edge = min(fract(turn), 1.0 - fract(turn));
	vec3 paint = texture(face, UV).rgb;
	vec4 grain = texture(surfaces, vec3(UV * 1.3, 0.0));
	float rusty = smoothstep(0.34 * aged + 0.1, 0.34 * aged - 0.06, grain.a) * step(0.02, aged);
	float ring = step(0.46, r) * step(r, 0.985);
	paint *= 0.62 * mix(1.0, 0.66 + 0.6 * grain.a, 0.5 + 0.4 * aged);
	ALBEDO = mix(paint, grain.rgb * vec3(0.95, 0.85, 0.75), rusty * 0.75);
	METALLIC = 0.35 * (1.0 - rusty);
	ROUGHNESS = mix(0.42, 0.9, max(rusty, 0.5 * aged));
	float inside = float((pocket - sector + 19) % 19 < sector_length) * ring;
	// Glut kriecht von außen und von den Stegen in die Fächer.
	float ember = 0.25 + 0.5 * smoothstep(0.3, 0.0, edge) + 1.5 * smoothstep(0.84, 0.97, r) + 0.3 * grain.a;
	vec3 glow = vec3(1.0, 0.43, 0.07) * inside * sector_heat * ember;
	glow += vec3(1.0, 0.55, 0.16) * float(pocket == winner) * ring * winner_heat;
	EMISSION = glow * (0.4 + 1.4 * dot(paint, vec3(0.5)));
	EMISSION += glow * 0.28;
}
