shader_type spatial;
// Alle Möbel in einem Material: UV2.x wählt die Lage im Texturstapel.
// surfaces: Farbe (Verdeckung eingerechnet), Alpha = Rauheit. bumps: Normale in xy, z = Metall.

uniform sampler2DArray surfaces : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2DArray bumps : repeat_enable, filter_linear_mipmap;
uniform float relief = 1.0;

varying flat float layer;
varying flat vec3 shade;

void vertex() {
	layer = UV2.x;
	shade = COLOR.rgb;
}

void fragment() {
	vec4 surface = texture(surfaces, vec3(UV, layer));
	vec3 bump = texture(bumps, vec3(UV, layer)).rgb;
	vec2 tilt = (bump.xy * 2.0 - 1.0) * relief;
	NORMAL = normalize(TANGENT * tilt.x + BINORMAL * tilt.y + NORMAL * sqrt(max(1.0 - dot(tilt, tilt), 0.05)));
	ALBEDO = surface.rgb * shade;
	ROUGHNESS = surface.a;
	METALLIC = bump.b;
	SPECULAR = 0.35;
}
