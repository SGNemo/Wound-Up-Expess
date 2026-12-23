shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx, alpha_to_coverage, depth_draw_opaque;
// Fell aus Schichten: UV2.x sagt, wie hoch die Schicht liegt (0 = Haut, 1 = Haarspitze).
// CUSTOM0 = Lage im Ruhezustand + Haarlänge, COLOR = Haut, helles Fell, Mundfleisch.

uniform float hair = 0.04;
uniform vec3 fur : source_color = vec3(0.7, 0.45, 0.15);
uniform vec3 fur_light : source_color = vec3(0.9, 0.7, 0.4);
uniform vec3 skin : source_color = vec3(0.8, 0.45, 0.35);
uniform vec3 wind = vec3(0.0);
uniform float thick = 240.0;  // Haare je Meter

varying vec3 rest;
varying float len;
varying float high;
varying vec4 kind;

float hash1(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), f.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = CUSTOM0.xyz;
	len = CUSTOM0.w * hair;
	high = UV2.x;
	kind = COLOR;
	vec3 down = (inverse(MODEL_MATRIX) * vec4(0.0, -1.0, 0.0, 0.0)).xyz;
	vec3 way = normalize(NORMAL + (down * 0.55 + wind) * high * high + 0.35 * (vec3(noise(rest * 14.0), noise(rest * 14.0 + 7.0), noise(rest * 14.0 + 19.0)) - 0.5) * high * 2.0);
	VERTEX += way * len * high;
}

// Ein Haar an dieser Stelle: x = wie dicht am Haar, y = wie hoch es wächst, zw = Würfel für die Farbe.
vec4 hair_at(vec3 p, vec3 up, float tuft, float far) {
	vec3 dice = hash3(floor(p));
	vec3 off = fract(p) - 0.5 - (dice - 0.5) * 0.35;
	off -= up * dot(off, up);
	float tall = (0.40 + 0.60 * dice.x) * (0.62 + 0.6 * tuft);
	float wide = 0.52 * (1.0 - pow(high / tall, 1.6));
	return vec4(high > tall ? 0.0 : 1.0 - smoothstep(wide - 0.10 - far, wide + 0.10 + far, length(off)), tall, dice.yz);
}

void fragment() {
	float coarse = noise(rest * 9.0);
	// Haare je Bildpunkt. PROJECTION_MATRIX ist in y gespiegelt, darum abs.
	float dense = 2.0 * -VERTEX.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) * thick;
	// Ein Haar, das schmaler als das Raster ist, flimmert bei jeder Bewegung. Darum wird der Haarstrich mit dem
	// Abstand gröber, weich übergeblendet zwischen zwei Größen, und die Unterschiede von Haar zu Haar kleiner.
	float level = max(log2(dense * 3.6), 0.0);
	float calm = smoothstep(0.0, 1.5, level);
	if (high > 0.001) {
		if (len < 0.0015) discard;
		vec3 up = normalize(cross(dFdx(rest), dFdy(rest)));
		// Strähnen: benachbarte Haare neigen sich oben zusammen
		vec3 lock = (vec3(noise(rest * 38.0), noise(rest * 38.0 + 11.0), noise(rest * 38.0 + 23.0)) - 0.5) * len * 1.5 * high;
		lock += (vec3(noise(rest * 95.0), noise(rest * 95.0 + 5.0), noise(rest * 95.0 + 17.0)) - 0.5) * len * 0.7 * high;
		vec3 p = (rest + lock + vec3(0.0, len * 1.25 * high, 0.0)) * thick * exp2(-floor(level));
		float tuft = noise(rest * 21.0);
		vec4 strand = mix(hair_at(p, up, tuft, calm * 0.12), hair_at(p * 0.5, up, tuft, calm * 0.12), smoothstep(0.0, 1.0, fract(level)));
		if (strand.x < mix(0.35, 0.10, calm)) discard;
		vec2 dice = mix(strand.zw, vec2(0.5), calm * 0.70);
		vec3 tone = mix(fur, fur_light, smoothstep(0.25, 1.0, kind.g + (coarse - 0.5) * 0.9 + (noise(rest * 60.0) - 0.5) * 0.7 + (dice.y - 0.5) * 0.5));
		tone *= 0.78 + 0.44 * dice.x;
		tone = mix(tone, tone.grb * vec3(1.25, 0.95, 0.9), (dice.y - 0.5) * 0.25);
		tone *= 0.82 + 0.36 * coarse;
		ALBEDO = tone * mix(mix(0.10, 0.77, calm), mix(1.25, 1.12, calm), smoothstep(0.0, 0.8, high / max(strand.y, 0.05)) * smoothstep(0.0, 0.5, high));
		BACKLIGHT = tone * 0.35 * high;
		AO = mix(mix(0.35, 0.85, calm), 1.0, high);
		AO_LIGHT_AFFECT = 0.4;
		ROUGHNESS = 0.85;
		SPECULAR = 0.12 * high;
	} else {
		float pores = noise(rest * 230.0) * 0.5 + noise(rest * 90.0) * 0.5;
		vec3 bare = skin * (0.80 + 0.30 * coarse) * (0.90 + 0.2 * pores);
		bare = mix(bare, bare * vec3(1.12, 0.72, 0.70), smoothstep(0.45, 0.8, noise(rest * 26.0)) * 0.5);
		vec3 under = mix(fur, fur_light, kind.g) * mix(0.25, 0.6, calm);
		float maw = smoothstep(0.0, 0.3, kind.b);
		vec3 mouth = mix(vec3(0.42, 0.10, 0.10), vec3(0.030, 0.004, 0.008), smoothstep(0.35, 0.95, kind.b)) * (0.7 + 0.5 * pores);
		ALBEDO = mix(mix(under, bare, kind.r), mouth, maw);
		ROUGHNESS = mix(mix(1.0, 0.52 + 0.25 * pores, kind.r), 0.32, maw);
		SPECULAR = mix(0.1, 0.45, max(kind.r, maw));
		SSS_STRENGTH = 0.25 * kind.r;
	}
}
