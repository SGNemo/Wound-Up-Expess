shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Lider als Kugelschale um den Augapfel. up/low: Öffnung in Bogenmaß über und unter der Mitte.
uniform vec3 tone : source_color = vec3(0.6, 0.4, 0.2);
uniform float up = 0.8;
uniform float low = 0.7;
uniform float side = 1.0;  // 1 = linkes Auge, -1 = rechtes, außen ist immer +
uniform float tilt = 0.0;  // + = außen tiefer (traurig), - = innen tiefer (grimmig)

varying vec3 spot;

float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }

void vertex() { spot = normalize(VERTEX); }

void fragment() {
	vec3 d = normalize(spot);
	d.x *= side;
	float height = atan(d.y, max(d.z, 0.0001) + abs(d.x) * 0.25);
	if (d.z < 0.0) height = d.y > 0.0 ? 2.0 : -2.0;
	float top = up - tilt * d.x - 0.25 * d.x * d.x;
	float bottom = -low + 0.35 * d.x * d.x;
	if (height < top && height > bottom) discard;
	float edge = min(abs(height - top), abs(height - bottom));
	float fleck = hash(floor(spot * 90.0)) * 0.5 + hash(floor(spot * 47.0)) * 0.5;
	ALBEDO = tone * (0.62 + 0.45 * fleck) * mix(0.45, 1.0, smoothstep(0.0, 0.16, edge));
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
