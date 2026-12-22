// Eine Oberfläche für alles: Farbe aus den Eckpunkten, Struktur aus einem Bildstapel,
// darüber Rost. "wear" steuert, wie viel Rost zu sehen ist: 1 = Bruchbude, 0 = Luxuszug.
// UV.x = Sorte (TinMesh.Finish), UV.y = wie leicht die Stelle rostet.

uniform sampler2DArray surfaces : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2DArray bumps : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float tiles = 0.5;  // Kacheln je Längeneinheit des Objekts
uniform float wear : hint_range(0.0, 1.0) = 1.0;
uniform float relief = 1.0;

varying vec3 place;
varying vec3 up_is;
varying flat vec2 kind;
#ifdef SKINNED
varying vec3 now_up;
#endif

// Sorten: Lack, Metall, Holz, Stoff, Leder, Samt, Glut, glatt
const float LAYER[8] = float[](0.0, 0.0, 2.0, 3.0, 4.0, 5.0, 0.0, 2.0);
const float METAL[8] = float[](0.25, 0.75, 0.0, 0.0, 0.0, 0.0, 0.0, 0.1);
const float ROUGH[8] = float[](0.42, 0.34, 0.7, 0.98, 0.62, 0.95, 1.0, 0.35);
const float DETAIL[8] = float[](0.55, 0.55, 1.0, 1.0, 0.9, 0.8, 0.0, 0.0);

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void look(float layer, vec2 at, vec2 dx, vec2 dy, float weight, vec3 right, vec3 down, inout vec4 grain, inout vec3 bump) {
	grain += textureGrad(surfaces, vec3(at, layer), dx, dy) * weight;
	if (relief > 0.0) {
		vec2 tilt = textureGrad(bumps, vec3(at, layer), dx, dy).xy * 2.0 - 1.0;
		bump += (right * tilt.x + down * tilt.y) * weight;
	}
}

void vertex() {
	place = VERTEX;
	up_is = NORMAL;
#ifdef SKINNED
	// Struktur und Rost hängen an der Lage in Ruhe, sonst schwimmen sie über den bewegten Körper.
	now_up = NORMAL;
	place = CUSTOM2.xyz;
	up_is = CUSTOM3.xyz;
#endif
	kind = UV;
	COLOR.rgb = to_linear(COLOR.rgb);
}

void fragment() {
	int sort = int(kind.x + 0.5);
	if (sort == 6) {
		ALBEDO = vec3(0.0);
		EMISSION = COLOR.rgb * 2.2;
	} else {
		vec3 n = normalize(up_is);
		vec3 weight = pow(abs(n), vec3(8.0));
		weight = max(weight / (weight.x + weight.y + weight.z) - 0.1, 0.0);
		weight /= weight.x + weight.y + weight.z;
		vec3 p = place * tiles;
		vec3 dx = dFdx(p);
		vec3 dy = dFdy(p);
		vec4 grain = vec4(0.0);
		vec3 bump = vec3(0.0);
		// Nur Seiten abtasten, die man sieht: Bei ebenen Flächen ist das eine von dreien.
		if (weight.x > 0.0) {
			look(LAYER[sort], p.zy, dx.zy, dy.zy, weight.x, vec3(0.0, 0.0, 1.0), vec3(0.0, -1.0, 0.0), grain, bump);
		}
		if (weight.y > 0.0) {
			look(LAYER[sort], p.xz, dx.xz, dy.xz, weight.y, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0), grain, bump);
		}
		if (weight.z > 0.0) {
			look(LAYER[sort], p.xy, dx.xy, dy.xy, weight.z, vec3(1.0, 0.0, 0.0), vec3(0.0, -1.0, 0.0), grain, bump);
		}
		// Bei Blech ist die Lage der Rost selbst, sonst eine Struktur, geeicht auf mittleres Grau.
		bool tin = sort < 2;
		vec3 detail = tin ? vec3(0.66 + 0.6 * grain.a) : min(grain.rgb / 0.214, vec3(2.6));
		vec3 clean = COLOR.rgb * mix(vec3(1.0), detail, DETAIL[sort] * (0.35 + 0.65 * wear));
		// Bunt ist hier nichts, und Holz vergraut, statt zu rosten.
		float grey = dot(clean, vec3(0.3, 0.55, 0.15));
		clean = mix(vec3(grey), clean, 0.72 - 0.1 * wear);
		clean = mix(clean, vec3(grey) * vec3(1.0, 0.92, 0.82), 0.35 * wear * step(1.5, float(sort)) * step(float(sort), 2.5));
		float cover = tin ? wear * kind.y : 0.0;
		float rusty = smoothstep(cover + 0.12, cover - 0.08, grain.a) * step(0.001, cover);
		vec3 brown = mix(vec3(dot(grain.rgb, vec3(0.3, 0.55, 0.15))), grain.rgb, 0.62) * vec3(1.0, 0.92, 0.85);
		ALBEDO = mix(clean, brown, rusty * 0.92);
		METALLIC = METAL[sort] * (1.0 - rusty) * (1.0 - 0.4 * wear);
		ROUGHNESS = mix(ROUGH[sort] + 0.25 * wear * (1.0 - ROUGH[sort]), 0.9, rusty);
		SPECULAR = 0.4;
#ifdef SKINNED
		n = normalize(now_up);
#endif
		vec3 bent = normalize(n + bump * relief * mix(0.35, 1.0, wear));
		NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * bent, 0.0)).xyz);
	}
#ifdef FADING
	// Ausblenden als Korn statt durchsichtig: keine Sortierung, passt zum rauen Bild.
	if (fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) < fade) {
		discard;
	}
#endif
}
