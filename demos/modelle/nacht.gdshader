shader_type sky;
// Nachthimmel mit Sternen, Mond mit Hof und dünnen Wolken.
uniform vec3 oben : source_color;
uniform vec3 unten : source_color;
uniform vec3 mond = vec3(0.35, 0.45, 0.8);
uniform float sterne = 1.0;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(vec3(i, 1.0)), hash(vec3(i + vec2(1.0, 0.0), 1.0)), f.x), mix(hash(vec3(i + vec2(0.0, 1.0), 1.0)), hash(vec3(i + vec2(1.0, 1.0), 1.0)), f.x), f.y);
}

void sky() {
	float high = max(EYEDIR.y, 0.0);
	vec3 color = mix(unten, oben, pow(high, 0.45));
	vec3 cell = floor(EYEDIR * 160.0);
	float spark = hash(cell);
	vec3 off = fract(EYEDIR * 160.0) - 0.5;
	float star = step(0.9965, spark) * smoothstep(0.42, 0.0, length(off)) * (0.4 + 0.6 * hash(cell + 3.0));
	color += star * sterne * smoothstep(0.02, 0.35, high) * vec3(1.6, 1.7, 2.1);
	float near = dot(EYEDIR, normalize(mond));
	float disc = smoothstep(0.99925, 0.9994, near);
	float spots = noise(EYEDIR.xy * 90.0) * 0.35;
	color = mix(color, vec3(1.9, 1.85, 1.6) * (1.0 - spots), disc);
	color += pow(max(near, 0.0), 260.0) * vec3(0.16, 0.18, 0.24) + pow(max(near, 0.0), 24.0) * vec3(0.025, 0.03, 0.05);
	vec2 flat_ = EYEDIR.xz / (high + 0.18) * 1.4 + TIME * 0.004;
	float cloud = smoothstep(0.52, 0.85, noise(flat_) * 0.6 + noise(flat_ * 2.3) * 0.3 + noise(flat_ * 5.1) * 0.12);
	color = mix(color, unten * 1.25 + pow(max(near, 0.0), 12.0) * 0.12, cloud * 0.55 * smoothstep(0.03, 0.25, high));
	COLOR = color;
}
