shader_type spatial;
render_mode unshaded, shadows_disabled;
// Alles Glas der drei Gästeautomaten in einem Zeichenaufruf: Walzen, Bild im Aufsatz,
// Gewinntafel und Signallampe. UV2.x sagt, was es ist, UV2.y, zu welchem Automaten es gehört.
// Ohne TIME: Was sich bewegt, bestimmt slot_bank.gd.

const int STRIP = 12;

uniform sampler2D symbols : source_color, filter_linear_mipmap, repeat_disable;
uniform float symbol_count = 12.0;
uniform sampler2DArray surfaces : source_color, repeat_enable, filter_linear_mipmap;
uniform int strip[STRIP];  // Symbole auf dem Walzenband, für alle Walzen gleich
uniform vec3 at[3];  // Stand der drei Walzen je Automat, in Symbolen
uniform vec3 smear[3];  // so weit verwischt
uniform vec3 power;  // 0 = aus, 1 = jemand spielt
uniform vec3 win;
uniform ivec3 emblem;
uniform float aged = 1.0;

varying flat ivec2 part;

void vertex() {
	part = ivec2(UV2 + 0.5);
}

// Ein Symbol, premultipliziert. p von 0 bis 1.
vec4 symbol(int which, vec2 p, float zoom, vec2 dx, vec2 dy) {
	vec2 q = (p - 0.5) / zoom + 0.5;
	if (any(lessThan(q, vec2(0.01))) || any(greaterThan(q, vec2(0.99)))) {
		return vec4(0.0);
	}
	vec2 shrink = vec2(1.0, 1.0 / symbol_count) / zoom;
	vec4 color = textureGrad(symbols, vec2(q.x, (float(which) + q.y) / symbol_count), dx * shrink, dy * shrink);
	return vec4(color.rgb * color.a, color.a);
}

vec3 reels(vec2 uv, int machine, float light, float won) {
	float column = uv.x * 3.0;
	int reel = clamp(int(column), 0, 2);
	float x = fract(column);
	// Walze: Oben und unten rücken die Symbole zusammen. Sichtbar sind gut eineinhalb.
	float y = asin((uv.y * 2.0 - 1.0) * 0.86) / asin(0.86) * 0.86;
	float blur = smear[machine][reel];
	vec2 dx = vec2(dFdx(column), dFdx(y));
	vec2 dy = vec2(dFdy(column), dFdy(y));
	vec4 ink = vec4(0.0);
	for (int i = 0; i < 5; i++) {
		float down = y + 0.5 - at[machine][reel] + (float(i) - 2.0) * blur / 5.0;
		int cell = int(mod(floor(down), float(STRIP)));
		ink += symbol(strip[cell], vec2(x, fract(down)), 0.92, dx, vec2(dy.x, max(abs(dy.y), blur * 0.2))) / 5.0;
	}
	float middle = exp(-y * y * 5.0);
	vec3 paper = vec3(0.6, 0.42, 0.235) * (0.72 + 0.28 * sin(x * 3.1416));
	paper = mix(paper, vec3(1.0, 0.56, 0.17), won * middle * 0.6);
	vec3 color = paper * (1.0 - ink.a) + ink.rgb * 1.1;
	float bend = abs(uv.y * 2.0 - 1.0);
	color *= 1.0 - 0.85 * bend * bend * bend;
	float gap = min(x, 1.0 - x);
	color *= smoothstep(0.015, 0.06, gap);
	// Zeiger links und rechts der Gewinnreihe
	float side = min(uv.x, 1.0 - uv.x) * 3.0;
	float arrow = smoothstep(0.02, -0.02, side + abs(uv.y - 0.5) * 1.6 - 0.13);
	color = mix(color, vec3(0.62, 0.06, 0.03) * (1.0 + won), arrow);
	return color * mix(0.2, 1.0, light) * (1.0 + 0.35 * won * middle);
}

void fragment() {
	int machine = part.y;
	float light = power[machine];
	float won = win[machine];
	vec3 color;
	if (part.x == 0) {
		color = reels(UV, machine, light, won);
	} else if (part.x == 1) {
		// Bild im Aufsatz, von hinten beleuchtet
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		vec4 ink = symbol(emblem[machine], UV, 0.74, dFdx(UV), dFdy(UV));
		color = mix(vec3(0.78, 0.33, 0.07), vec3(0.22, 0.035, 0.012), smoothstep(0.0, 0.95, r));
		color *= 0.86 + 0.14 * smoothstep(-0.2, 0.2, sin(atan(p.y, p.x) * 16.0));
		color = (color * (1.0 - ink.a) + ink.rgb) * mix(0.16, 0.95, light) * (1.0 + 0.6 * won);
	} else if (part.x == 2) {
		// Gewinntafel: dreimal dasselbe
		vec2 p = vec2(UV.x * 3.0, UV.y);
		vec4 ink = symbol(emblem[machine], vec2(fract(p.x), p.y), 0.72, dFdx(p), dFdy(p));
		color = vec3(0.13, 0.03, 0.018) * (1.3 - UV.y);
		float rim = min(min(UV.x * 2.4, (1.0 - UV.x) * 2.4), min(UV.y, 1.0 - UV.y));
		color = mix(color, vec3(0.5, 0.27, 0.08), smoothstep(0.03, 0.045, rim) * smoothstep(0.085, 0.07, rim));
		color = (color * (1.0 - ink.a) + ink.rgb * 0.8) * mix(0.2, 0.75, light);
	} else {
		float front = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
		color = mix(vec3(0.16, 0.03, 0.012), vec3(1.0, 0.5, 0.14), won) * (0.35 + 0.65 * front) + vec3(0.7, 0.4, 0.16) * won * front * front;
	}
	if (part.x < 3 && aged > 0.05) {
		// Blindes, verrußtes Glas, vom Rand her
		vec2 rim = abs(UV * 2.0 - 1.0);
		float grime = texture(surfaces, vec3(UV * 0.32 + float(machine) * 0.31, 0.0)).a;
		float near_rim = smoothstep(0.35, 1.05, max(rim.x, rim.y));
		float dirt = smoothstep(0.25, 0.75, near_rim * 0.8 + (1.0 - grime) * 0.55) * aged;
		color = mix(color, color * vec3(0.38, 0.3, 0.22), dirt);
	}
	ALBEDO = color;
}
