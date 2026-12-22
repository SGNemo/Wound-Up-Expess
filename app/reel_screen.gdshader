shader_type spatial;
render_mode unshaded, shadows_disabled;
// Walzen, Gewinnlinie und Lampenrahmen in einem einzigen Zeichenaufruf.
// Ohne TIME: Was sich bewegt, bestimmt der Aufrufer über reel_screen.gd.

const vec2 SIZE = vec2(3.12, 1.98);
const vec2 INNER = vec2(2.8, 1.66);
const float BULGE = 0.72;  // 0 = flach, 1 = halbe Walze

uniform sampler2D symbols : source_color, filter_linear_mipmap, repeat_disable;
uniform float symbol_count = 12.0;  // Symbole untereinander in der Textur
uniform int paying = 8;  // so viele davon laufen vorbei
uniform int grid[15];
uniform int old_grid[15];
uniform float rest[5];  // Symbole, die noch durchlaufen
uniform int travel[5];  // Symbole, die insgesamt durchlaufen
uniform float blur[5];
uniform float heat[5];  // Walze, auf die gerade alles schaut
uniform float lit[15];
uniform float dim = 0.0;
uniform float pulse = 0.0;
uniform int line_rows[5];
uniform int line_from = 0;
uniform int line_length = 5;
uniform float line_strength = 0.0;
uniform float ember[15];  // Felder, die von innen glühen
uniform float fill[5];  // so weit ist die Walze gefüllt, von unten
uniform int fill_symbol[5];
uniform float stamp = 0.0;  // großes Fenster in der Mitte, in dem ein Symbol gezogen wird
uniform float stamp_at = 0.0;
uniform float stamp_blur = 0.0;
uniform float stamp_shine = 0.0;
uniform float chase = 0.0;
uniform float festive = 0.0;
uniform float aged = 0.0;  // 1 = blinde, fleckige Walzen
uniform sampler2DArray surfaces : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.16, 0.03, 0.06);

int symbol_at(int reel, int cell) {
	if (cell >= 0 && cell < 3) {
		return grid[reel * 3 + cell];
	}
	int old = cell + travel[reel];
	if (old >= 0 && old < 3) {
		return old_grid[reel * 3 + old];
	}
	return int(fract(sin(float(reel * 57 + cell * 131)) * 4375.85) * float(paying));
}

vec4 stamp_color(vec2 at, vec2 dx, vec2 dy) {
	float cell = floor(at.y);
	vec2 local = (vec2(at.x, at.y - cell) - 0.5) / 0.8 + 0.5;
	if (any(lessThan(local, vec2(0.01))) || any(greaterThan(local, vec2(0.99)))) {
		return vec4(0.0);
	}
	int symbol = int(mod(cell, float(paying)));
	vec2 shrink = vec2(1.0, 1.0 / symbol_count) / 0.8;
	vec4 color = textureGrad(symbols, vec2(local.x, (float(symbol) + local.y) / symbol_count), dx * shrink, dy * shrink);
	return vec4(color.rgb * color.a, color.a);
}

vec4 reel_color(int reel, vec2 at, vec2 dx, vec2 dy, float zoom, int fixed_symbol) {
	vec2 local = (vec2(at.x, fract(at.y)) - 0.5) / zoom + 0.5;
	if (any(lessThan(local, vec2(0.01))) || any(greaterThan(local, vec2(0.99)))) {
		return vec4(0.0);
	}
	vec2 shrink = vec2(1.0, 1.0 / symbol_count) / zoom;
	vec2 uv = vec2(local.x, (float(fixed_symbol >= 0 ? fixed_symbol : symbol_at(reel, int(floor(at.y)))) + local.y) / symbol_count);
	return textureGrad(symbols, uv, dx * shrink, dy * shrink);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

vec3 frame(vec2 p) {
	vec2 half_size = (SIZE + INNER) / 4.0;
	bool flat_side = abs(p.y) > INNER.y / 2.0;
	float step_size = 0.156;
	float along = flat_side ? p.x : p.y;
	float number = floor(along / step_size + 0.5);
	vec2 bulb = flat_side ? vec2(number * step_size, sign(p.y) * half_size.y) : vec2(sign(p.x) * half_size.x, number * step_size);
	float way = flat_side ? number * sign(p.y) : -number * sign(p.x);
	float on = 0.5 + 0.5 * sin(6.2832 * (way / 4.0 - chase));
	on = mix(0.3 + 0.25 * on, on * on, festive);
	float d = length(p - bulb);
	vec3 color = vec3(0.028, 0.012, 0.014);
	color += vec3(1.0, 0.45, 0.13) * exp(-d * 26.0) * on;
	return mix(color, mix(vec3(0.35, 0.12, 0.03), vec3(1.0, 0.82, 0.5), on), smoothstep(0.045, 0.034, d));
}

void fragment() {
	vec2 p = (UV - 0.5) * SIZE;
	// Walzen sind rund: Oben und unten rücken die Symbole zusammen.
	vec2 q = (vec2(p.x / INNER.x, asin(clamp(p.y / INNER.y * 2.0 * BULGE, -1.0, 1.0)) / asin(BULGE) * 0.5) + 0.5) * vec2(5.0, 3.0);
	vec2 dx = dFdx(q);
	vec2 dy = dFdy(q);
	if (any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(5.0, 3.0)))) {
		ALBEDO = frame(p);
	} else {
		int reel = clamp(int(q.x), 0, 4);
		int row = clamp(int(q.y), 0, 2);
		float shine = lit[reel * 3 + row];
		float column = fract(q.x);
		vec3 color = tint * (0.55 + 0.45 * sin(column * 3.1416));
		vec2 center = vec2(column, fract(q.y)) - 0.5;
		color += vec3(0.75, 0.36, 0.07) * shine * (0.55 + 0.45 * pulse) * exp(-dot(center, center) * 6.0);
		color += vec3(0.35, 0.12, 0.03) * heat[reel] * (0.6 + 0.4 * pulse);
		float glows = ember[reel * 3 + row];
		color += vec3(0.8, 0.2, 0.02) * glows * (0.5 + 0.3 * pulse) * exp(-dot(center, center) * 4.0);
		float height = 1.0 - q.y / 3.0 + 0.02 * sin(q.x * 23.0 + pulse * 5.0) + 0.012 * sin(q.x * 51.0 - pulse * 7.0);
		float front = fill[reel] * 1.1 - height;
		bool filled = fill[reel] > 0.0 && front > 0.0;
		if (filled) {
			color = mix(vec3(0.95, 0.34, 0.04), vec3(0.38, 0.06, 0.01), smoothstep(0.0, 0.62, abs(column - 0.5) * 1.3 + 0.15 * pulse));
		}
		float zoom = 0.84 + 0.12 * shine * pulse;
		vec4 symbol = vec4(0.0);
		if (blur[reel] < 0.02) {
			symbol = reel_color(reel, vec2(column, q.y - rest[reel]), dx, dy, zoom, filled ? fill_symbol[reel] : -1);
			symbol.rgb *= symbol.a;
		} else {
			vec2 smear = vec2(dy.x, max(abs(dy.y), blur[reel] / 14.0));
			for (int i = 0; i < 7; i++) {
				vec4 part = reel_color(reel, vec2(column, q.y - rest[reel] + (float(i) - 3.0) * blur[reel] / 7.0), dx, smear, zoom, -1);
				symbol += vec4(part.rgb * part.a, part.a) / 7.0;
			}
		}
		color = color * (1.0 - symbol.a) + symbol.rgb;
		color *= 1.0 - 0.72 * dim * (1.0 - shine);
		if (fill[reel] > 0.0) {
			color += vec3(1.0, 0.62, 0.2) * exp(-abs(front) * 22.0) * step(fill[reel], 0.999);
		}
		float bend = abs(q.y / 1.5 - 1.0);
		color *= 1.0 - 0.6 * bend * bend * bend;
		color = mix(color, vec3(0.42, 0.23, 0.07), smoothstep(0.03, 0.012, min(column, 1.0 - column)) * step(0.05, q.x) * step(q.x, 4.95));
		if (line_strength > 0.0) {
			float d = 9.0;
			for (int i = 0; i < line_length - 1; i++) {
				d = min(d, segment(q, vec2(float(line_from + i) + 0.5, float(line_rows[i]) + 0.5), vec2(float(line_from + i) + 1.5, float(line_rows[i + 1]) + 0.5)));
			}
			color += vec3(1.0, 0.42, 0.1) * exp(-d * 16.0) * 0.5 * line_strength;
			color = mix(color, vec3(1.0, 0.86, 0.5), smoothstep(0.034, 0.018, d) * line_strength * (1.0 - 0.75 * symbol.a * shine));
		}
		if (aged > 0.01) {
			float dirt = smoothstep(0.08, 0.34, textureGrad(surfaces, vec3(p * 0.55, 1.0), dFdx(p) * 0.55, dFdy(p) * 0.55).r);
			float flakes = textureGrad(surfaces, vec3(p * 0.7 + 0.37, 0.0), dFdx(p) * 0.7, dFdy(p) * 0.7).a;
			float grey = dot(color, vec3(0.3, 0.5, 0.2));
			vec3 old = mix(vec3(grey), color, 0.7) * vec3(1.0, 0.86, 0.72) * (0.45 + 0.75 * dirt);
			old = mix(old, vec3(0.14, 0.07, 0.035) * (0.4 + dirt), smoothstep(0.2, 0.12, flakes) * 0.75);
			color = mix(color, old, aged * (1.0 - 0.6 * max(shine, glows)));
		}
		if (stamp > 0.0) {
			color *= 1.0 - 0.8 * stamp;
			vec2 at = p / 1.46 + 0.5;
			vec2 edge = abs(p) / (0.73 * stamp);
			float border = max(edge.x, edge.y);
			color += vec3(1.0, 0.36, 0.06) * exp(-max(length(p) - 0.7, 0.0) * 5.0) * stamp_shine * (0.35 + 0.15 * pulse);
			if (border < 1.0) {
				vec3 inside = mix(vec3(0.10, 0.03, 0.015), vec3(0.62, 0.17, 0.02), stamp_shine * exp(-dot(p, p) * 3.0));
				vec4 drawn = vec4(0.0);
				vec2 px = dFdx(p) / 1.46;
				vec2 py = dFdy(p) / 1.46;
				for (int i = 0; i < 5; i++) {
					drawn += stamp_color(vec2(at.x, at.y + stamp_at + (float(i) - 2.0) * stamp_blur / 5.0), px, py) / 5.0;
				}
				inside = inside * (1.0 - drawn.a) + drawn.rgb;
				inside *= 1.0 - 0.7 * pow(edge.y, 4.0) * (1.0 - stamp_shine);
				color = mix(inside, vec3(0.85, 0.48, 0.16), smoothstep(0.94, 0.955, border));
			}
		}
		ALBEDO = color;
	}
}
