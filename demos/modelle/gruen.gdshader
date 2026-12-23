shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Blätter und Halme. Das Alpha der Ecken sagt, wie weit sie im Wind schwingen.
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 ton : source_color = vec3(1.0);
uniform float wind = 1.0;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.1 + place.x * 0.25 + place.z * 0.2) + 0.5 * sin(TIME * 2.7 + place.x * 0.9);
	VERTEX.xz += vec2(0.05, 0.03) * gust * COLOR.a * wind;
	COLOR.rgb = (0.35 + 0.65 * COLOR.a) * vec3(0.82 + 0.36 * fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 4375.5));
}

void fragment() {
	vec4 leaf = texture(farbe, UV);
	ALBEDO = leaf.rgb * ton * COLOR.rgb;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = leaf.rgb * 0.35;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
