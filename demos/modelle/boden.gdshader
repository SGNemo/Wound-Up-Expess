shader_type spatial;
render_mode depth_prepass_alpha;
// Waldboden mit Wegen, Wiese und Matsch nach der Karte boden.webp.
uniform sampler2D karte : filter_linear_mipmap;
uniform sampler2D laub : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D laub_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weg : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weg_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wiese : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wiese_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 map = texture(karte, UV).rgb;
	vec2 at = UV * vec2(136.0, 76.0);
	vec3 a = texture(laub, at / 4.0).rgb * vec3(0.62, 0.6, 0.66);
	vec3 b = texture(weg, at / 3.2).rgb;
	vec3 c = texture(wiese, at / 3.0).rgb;
	float grain = dot(b, vec3(0.6)) - dot(a, vec3(0.9)) * 0.5;
	float path = smoothstep(0.35, 0.65, map.r + grain * 0.35);
	float green = smoothstep(0.3, 0.75, map.g) * (1.0 - path) * 0.8;
	float mud = smoothstep(0.35, 0.75, map.b);
	vec3 color = mix(a, c * vec3(0.55, 0.7, 0.42), green);
	color = mix(color, b * vec3(0.92, 0.72, 0.55), path);
	color = mix(color, color * 0.32, mud);
	ALBEDO = color;
	vec3 n = mix(texture(laub_n, at / 4.0).rgb, texture(wiese_n, at / 3.0).rgb, green);
	NORMAL_MAP = mix(mix(n, texture(weg_n, at / 3.2).rgb, path), vec3(0.5, 0.5, 1.0), mud * 0.75);
	ROUGHNESS = mix(0.95, 0.12, mud);
	vec2 edge = smoothstep(vec2(0.0), vec2(0.05, 0.08), UV) * smoothstep(vec2(0.0), vec2(0.05, 0.08), 1.0 - UV);
	ALPHA = edge.x * edge.y;
}
