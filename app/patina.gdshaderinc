// Eine Oberfläche für alles. Farbe und Sorte kommen aus den Eckpunkten, dazu die Lage auf
// dem Blech (CUSTOM0). Daraus folgt, wo es altert: Rost sitzt an Kanten, unter Nieten und
// läuft von dort nach unten. Nieten, Schweißraupen und gerundete Kanten entstehen hier,
// nicht im Modell, und kosten darum keine Eckpunkte.
// "wear": 1 = Bruchbude, 0 = Luxuszug.

uniform sampler2DArray surfaces : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray bumps : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chips : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;  // Abplatzer, Läufe, Schmutz, Pickel
uniform float tiles = 0.5;
uniform float unit = 1.0;  // so viele Objekteinheiten sind 10 cm
uniform float wear : hint_range(0.0, 1.0) = 1.0;
uniform float relief = 1.0;

varying vec3 place;
varying vec3 up_is;
varying vec3 along_is;
varying vec3 updown_is;
varying flat vec2 kind;
varying vec4 plate;
varying flat vec4 joint;  // Naht, Nietradius, Zufall, senkrecht
#ifdef SKINNED
varying vec3 now_up;
#endif

// Sorten: Lack, Metall, Holz, Stoff, Leder, Samt, Glut, glatt, Dielen
const float LAYER[9] = float[](1.0, 1.0, 2.0, 3.0, 4.0, 5.0, 0.0, 2.0, 6.0);
const float METAL[9] = float[](0.1, 0.85, 0.0, 0.0, 0.0, 0.0, 0.0, 0.1, 0.0);
const float ROUGH[9] = float[](0.3, 0.3, 0.72, 0.98, 0.62, 0.95, 1.0, 0.35, 0.62);
const float DETAIL[9] = float[](0.25, 0.35, 1.0, 1.0, 0.9, 0.8, 0.0, 0.0, 1.0);

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	place = VERTEX;
	up_is = NORMAL;
	along_is = TANGENT;
	updown_is = BINORMAL;
#ifdef SKINNED
	// Struktur und Rost hängen an der Lage in Ruhe, sonst schwimmen sie über den bewegten Körper.
	now_up = NORMAL;
	place = CUSTOM2.xyz;
	up_is = CUSTOM3.xyz;
#endif
	kind = UV;
	plate = CUSTOM0;
	joint = CUSTOM1;
	COLOR.rgb = to_linear(COLOR.rgb);
}

float hash(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

void fragment() {
	int sort = int(kind.x + 0.5);
	if (sort == 6) {
		ALBEDO = vec3(0.0);
		// Scheiben sind staubig und leuchten zum Rand hin schwächer.
		float dust = 1.0;
		if (plate.z > 0.0) {
			vec2 rim = (plate.zw - abs(plate.xy)) / plate.zw;
			dust = (0.45 + 0.75 * texture(chips, plate.xy * tiles * 1.7 + joint.zz).b) * smoothstep(-0.25, 0.6, min(rim.x, rim.y)) * (0.8 + 0.3 * plate.y / plate.w);
		}
		EMISSION = COLOR.rgb * 2.2 * dust;
	} else {
		vec3 n = normalize(up_is);
		vec3 across;
		vec3 upward;
		vec2 at;
		vec2 half_size;
		vec2 shift = vec2(0.0);
		bool flat_plate = plate.z > 0.0;
		if (flat_plate) {
			across = normalize(along_is);
			upward = normalize(updown_is);
			at = plate.xy;
			half_size = plate.zw;
			shift = vec2(hash(joint.z + 1.0), hash(joint.z + 7.3));
		} else {
			// Fertige Modelle wissen nichts von ihren Blechen: Seite nach der Normalen wählen.
			vec3 a = abs(n);
			if (a.y > a.x && a.y > a.z) {
				at = place.xz; across = vec3(1.0, 0.0, 0.0); upward = vec3(0.0, 0.0, 1.0);
			} else if (a.x > a.z) {
				at = place.zy; across = vec3(0.0, 0.0, 1.0); upward = vec3(0.0, 1.0, 0.0);
			} else {
				at = place.xy; across = vec3(1.0, 0.0, 0.0); upward = vec3(0.0, 1.0, 0.0);
			}
			half_size = vec2(1e3);
		}
		bool tin = sort < 2;
		float fine = length(fwidth(at)) / unit;  // 10-cm-Einheiten je Bildpunkt
		vec2 uv = at * tiles + shift;
		if (sort == 2 || sort == 7) {
			uv = uv.yx;
		} else if (sort == 8) {
			uv = at * 0.085 + shift;
		}
		vec3 grain = texture(surfaces, vec3(uv, LAYER[sort])).rgb;
		vec4 marks = texture(chips, at * tiles * 1.15 + shift);
		vec2 bend = vec2(0.0);
		if (relief > 0.0) {
			bend = (texture(bumps, vec3(uv, LAYER[sort])).xy * 2.0 - 1.0) * (tin ? 0.25 * wear : (sort == 8 ? 0.9 : 0.8));
			if (sort == 2 || sort == 7) bend = bend.yx;
		}

		// Abstand zu den Rändern des Blechs
		vec2 gap = half_size - abs(at);
		float edge = min(gap.x, gap.y) / unit;
		vec2 outward = gap.x < gap.y ? vec2(sign(at.x), 0.0) : vec2(0.0, sign(at.y));
		float seam = flat_plate ? exp(-edge / 0.03) : 0.0;
		float shade = 1.0;
		float halo = 0.0;
		float drip = 0.0;
		float rivet = 0.0;
		float bead = 0.0;
		vec4 runs = vec4(0.5);
		float standing = joint.w;
		if (flat_plate) {
			float bevel = 1.0 - smoothstep(0.0, max(0.011, fine * 1.2), edge);
			bend += outward * bevel * 0.75;
			int seam_kind = int(joint.x + 0.5);
			if (seam_kind > 0 && seam_kind < 5) {
				float r = joint.y;
				float inset = r * 1.9;
				// 1 = oben und unten, 2 = ringsum, 3 = links und rechts, 4 = zwei Reihen oben und unten
				for (int row = 0; row < 2; row++) {
					bool level = row == 0;
					if ((level && seam_kind == 3) || (!level && (seam_kind == 1 || seam_kind == 4))) continue;
					float reach = level ? half_size.x : half_size.y;
					float s = level ? at.x : at.y;
					float side = level ? at.y : at.x;
					float rim = (level ? half_size.y : half_size.x) - inset;
					float count = max(1.0, floor((reach - inset) * 2.0 / (r * 5.2) + 0.5));
					float pitch = (reach - inset) * 2.0 / count;
					float cell = clamp(floor((s + reach - inset) / pitch + 0.5), 0.0, count);
					float ds = s - (cell * pitch - reach + inset);
					float line = side < 0.0 ? -rim : rim;
					if (seam_kind == 4 && abs(side) < rim - r * 1.8) {
						line -= sign(line) * r * 3.6;
					}
					float dl = side - line;
					vec2 d = level ? vec2(ds, dl) : vec2(dl, ds);
					float far = length(d);
					float soft = clamp(fine * unit / r * 0.9, 0.05, 0.9);
					float dome = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, far / r);
					bend = mix(bend, d / r * 1.25, dome * (1.0 - smoothstep(0.5, 1.4, fine * unit / r)));
					rivet = max(rivet, dome);
					shade *= 1.0 - 0.6 * (1.0 - dome) * (1.0 - smoothstep(1.0, 1.75, far / r));
					halo = max(halo, 1.0 - smoothstep(1.0, 3.0 + 1.5 * hash(cell + joint.z), far / r));
					// Wasser läuft von jeder Niete nach unten, von mancher weiter.
					if (standing > 0.5 && d.y < 0.0) {
						float lucky = hash(cell * 3.1 + joint.z + (line > 0.0 ? 5.0 : 0.0));
						float reach_down = unit * (0.05 + 0.4 * lucky * lucky);
						float thin = smoothstep(r * (1.15 + d.y * d.y * 0.0), r * 0.2, abs(d.x + r * 0.35 * sin(d.y / r * 0.33 + cell)));
						drip = max(drip, thin * exp(d.y / reach_down) * (0.35 + 0.65 * lucky));
					}
				}
			} else if (seam_kind == 5) {
				// Schweißraupe: Schuppe an Schuppe
				float ripple = fract(at.x / joint.y + 0.35 * sin(at.y / joint.y));
				bend += vec2(ripple * 1.3 - 0.65, 0.0) * (1.0 - smoothstep(0.3, 1.0, fine * unit / joint.y));
				shade *= 0.55 + 0.45 * smoothstep(0.0, 0.35, ripple);
				bead = 1.0;
			}
			if (tin && standing > 0.5) {
				runs = texture(chips, vec2(at.x * 0.75, at.y * 0.22) / unit + shift.yx);
				float down = (half_size.y - at.y) / unit;
				drip = max(drip, pow(runs.g, 3.0) * exp(-down / (0.12 + 0.5 * runs.b)) * 0.9);
			}
		}

		vec3 detail = min(grain / 0.214, vec3(2.6));
		vec3 clean = COLOR.rgb * mix(vec3(1.0), detail, DETAIL[sort] * (0.35 + 0.65 * wear));
		float grey = dot(clean, vec3(0.3, 0.55, 0.15));
		float metal = METAL[sort];
		float rough = ROUGH[sort];
		if (tin) {
			float prone = kind.y * wear;
			float foot = flat_plate && standing > 0.5 ? exp(-(at.y + half_size.y) / unit / 0.07) : 0.0;
			float blotch = smoothstep(0.62, 1.0, marks.b);
			float cover = clamp(prone * (0.05 + 0.85 * seam + 0.75 * halo + 0.8 * drip + 0.5 * foot + 0.4 * blotch), 0.0, 0.97);
			if (!flat_plate) cover = prone * (0.25 + 0.6 * blotch);
			float soft = 0.035 + 0.3 * smoothstep(0.004, 0.05, fine);
			float rusty = cover > 0.003 ? smoothstep(cover + soft, cover - soft, marks.r) : 0.0;
			float stain = clamp(smoothstep(cover + 0.3, cover, marks.r) * 0.55 + drip * prone * 1.5, 0.0, 0.85) * step(0.003, cover);
			// Lack: unten und an den Nähten Dreck, oben ausgeblichen
			clean *= 1.0 - wear * (0.45 * seam + 0.25 * (1.0 - marks.b) + 0.2 * foot);
			clean = mix(clean, vec3(grey), 0.12 * wear);
			clean *= 0.86 + 0.28 * hash(joint.z + 3.0) * float(flat_plate) + 0.14 * float(!flat_plate);
			vec3 rust_color = texture(surfaces, vec3(at * tiles * 0.8 + shift.yx, 0.0)).rgb;
			float deep = smoothstep(0.02, 0.35, cover - marks.r);
			rust_color = mix(rust_color * vec3(0.85, 0.75, 0.7), rust_color * vec3(0.42, 0.4, 0.42), deep) * (0.75 + 0.5 * marks.a);
			// Bruchkante des Lacks: heller Rand, dahinter der Rost etwas tiefer
			float lip = smoothstep(cover + 0.09, cover + 0.03, marks.r) * (1.0 - rusty) * step(0.02, cover) * (1.0 - smoothstep(0.004, 0.02, fine));
			clean = mix(clean, vec3(0.15, 0.055, 0.022), stain);
			clean = mix(clean, clean * 1.5 + 0.02, lip * 0.6);
			// Blank gescheuerte Kanten und, wenn der Zug fein wird, Messingnieten
			float bare = flat_plate ? (1.0 - smoothstep(0.004, 0.012 + fine, edge + marks.a * 0.012)) * (1.0 - rusty) * 0.7 : 0.0;
			float fancy = rivet * (1.0 - smoothstep(0.15, 0.6, wear));
			clean = mix(clean, vec3(0.42, 0.34, 0.27), bare * (1.0 - 0.6 * wear));
			clean = mix(clean, vec3(0.62, 0.36, 0.12), fancy);
			clean = mix(clean, clean * 0.7 + vec3(0.03, 0.022, 0.016), bead * wear);
			metal = mix(max(metal, max(bare * 0.8, max(fancy * 0.9, bead * 0.5))), 0.0, max(rusty, stain * 0.7));
			rough = mix(rough + wear * (0.12 + 0.35 * (1.0 - marks.b)), 0.88, max(rusty, stain * 0.6));
			ALBEDO = mix(clean, rust_color, rusty) * shade * (1.0 - 0.45 * rusty * seam);
			bend += (dFdx(marks.r) * vec2(1.0, 0.0)) * 0.0;
			bend *= mix(1.0, 1.25, rusty);
		} else {
			clean = mix(vec3(grey), clean, 0.8);
			if (sort == 2 || sort == 8) {
				clean = mix(clean, vec3(grey) * vec3(1.0, 0.92, 0.82), 0.3 * wear);
				clean *= 1.0 - (0.55 * exp(-edge / 0.02) * float(flat_plate) + 0.2 * (1.0 - marks.b)) * mix(0.4, 1.0, wear);
				rough += 0.2 * (marks.b - 0.5);
			}
			ALBEDO = clean * shade;
		}
		METALLIC = metal;
		ROUGHNESS = clamp(rough, 0.12, 1.0);
		SPECULAR = 0.45;
		AO = shade;
#ifdef SKINNED
		n = normalize(now_up);
#endif
		vec3 bent = normalize(n + (across * bend.x + upward * bend.y) * max(relief, 0.0));
		NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * bent, 0.0)).xyz);
	}
#ifdef FADING
	// Ausblenden als Korn statt durchsichtig: keine Sortierung, passt zum rauen Bild.
	if (fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) < fade) {
		discard;
	}
#endif
}
