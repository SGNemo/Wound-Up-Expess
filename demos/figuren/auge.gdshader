shader_type spatial;
// Augapfel, Blick ist +z. Die Iris liegt etwas hinter der Hornhaut, darum wirkt sie tief.
uniform vec3 iris : source_color = vec3(0.4, 0.25, 0.1);
uniform float pupil = 0.4;   // Anteil der Iris
uniform float reach = 0.62;  // Winkel der Iris

varying vec3 spot;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { spot = normalize(VERTEX); }

void fragment() {
	vec3 d = normalize(spot);
	vec3 look = normalize((inverse(MODEL_MATRIX) * vec4((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz, 0.0)).xyz);
	vec3 inner = d + look * 0.10 * smoothstep(0.55, 1.0, d.z);
	float angle = atan(length(inner.xy), inner.z);
	float r = angle / reach;
	float turn = atan(inner.y, inner.x);
	float rays = noise(vec2(turn * 14.0, r * 3.0)) * 0.6 + noise(vec2(turn * 37.0, r * 5.0)) * 0.4;
	vec3 white = mix(vec3(0.86, 0.82, 0.74), vec3(0.72, 0.50, 0.42), smoothstep(0.9, 2.4, angle));
	float vein = smoothstep(0.62, 0.70, noise(vec2(turn * 9.0 + noise(spot.xy * 30.0) * 1.5, angle * 4.0))) * smoothstep(1.0, 1.7, angle);
	white = mix(white, vec3(0.68, 0.24, 0.20), vein * 0.35);
	vec3 color = iris * mix(0.55, 1.7, rays) * mix(1.5, 0.55, smoothstep(pupil, 1.0, r));
	color = mix(color, vec3(0.012), smoothstep(pupil + 0.04, pupil - 0.03, r));
	color = mix(color, iris * 0.12, smoothstep(0.80, 0.98, r));
	ALBEDO = mix(color, white, smoothstep(0.96, 1.06, r));
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
}
