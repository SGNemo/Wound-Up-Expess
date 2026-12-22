shader_type spatial;
render_mode unshaded, shadows_disabled;
// Glutbett hinter einem Rost: Kohlen mit glühenden Ritzen, darüber Flammen.
// Ohne TIME: Uhr und Hitze gibt der Aufrufer vor. Maße im Raum des Netzes.

uniform vec2 middle = vec2(0.0);
uniform vec2 size = vec2(1.3, 0.4);
uniform float heat = 0.5;  // 0 = fast aus, 1 = kocht
uniform float clock = 0.0;

varying vec2 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	at = (VERTEX.xy - middle) / size + 0.5;
}

void fragment() {
	vec2 p = vec2(at.x * size.x / size.y, at.y);
	// Kohlen: Abstand zu den zwei nächsten Brocken, dazwischen glüht es.
	vec2 q = p * 6.0;
	float first = 9.0;
	float second = 9.0;
	float tone = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 cell = floor(q) + vec2(float(i % 3 - 1), float(i / 3 - 1));
		float d = length(cell + 0.2 + 0.6 * vec2(hash(cell), hash(cell + 7.7)) - q);
		if (d < first) {
			second = first;
			first = d;
			tone = hash(cell + 3.1);
		} else {
			second = min(second, d);
		}
	}
	float breath = 0.75 + 0.25 * sin(clock * (1.1 + tone) + tone * 40.0);
	float crack = 1.0 - smoothstep(0.0, 0.32, second - first);
	float bed = 1.0 - smoothstep(0.38, 0.6, at.y + 0.1 * noise(vec2(p.x * 4.0, 3.0)));
	float ember = (crack * 1.1 + 0.32 * tone) * breath * mix(0.45, 1.25, heat);
	// Flammen: Rauschen, das nach oben zieht und dabei ausdünnt.
	float lick = noise(vec2(p.x * 4.5, p.y * 2.6 - clock * 2.3)) * 0.65 + noise(vec2(p.x * 10.0 + 5.0, p.y * 5.0 - clock * 3.9)) * 0.35;
	float reach = mix(0.35, 1.3, heat);
	float flame = smoothstep(0.0, 0.42, lick - at.y / reach * 0.72 + 0.12) * mix(0.35, 1.0, heat);
	float hot = max(ember * bed, flame * (1.0 - 0.45 * bed));
	vec3 color = mix(vec3(0.02, 0.008, 0.005), vec3(0.75, 0.11, 0.01), smoothstep(0.05, 0.45, hot));
	color = mix(color, vec3(1.0, 0.42, 0.06), smoothstep(0.4, 0.8, hot));
	ALBEDO = mix(color, vec3(1.0, 0.8, 0.36), smoothstep(0.85, 1.25, hot));
}
