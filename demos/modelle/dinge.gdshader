shader_type spatial;
// Farbe und Relief aller Dinge. Relief: x, y und statt z die Rauheit. Das Metall steht im Alpha der Ecken.
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 bump = texture(relief, UV).rgb;
	ALBEDO = texture(farbe, UV).rgb * COLOR.rgb;
	NORMAL_MAP = vec3(bump.rg, 1.0);
	ROUGHNESS = bump.b;
	METALLIC = COLOR.a * 0.8;
}
