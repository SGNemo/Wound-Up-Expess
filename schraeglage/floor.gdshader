shader_type spatial;
// Dielen des Hauses, riesig, ziehen unter dem Zug durch.

uniform sampler2DArray surfaces : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float gone = 0.0;
varying vec2 spot;

void vertex() {
	spot = vec2(VERTEX.x, VERTEX.z - gone);
}

void fragment() {
	float board = spot.x / 3.4;
	float edge = abs(fract(board) - 0.5) * 2.0;
	vec3 wood = texture(surfaces, vec3(spot.y * 0.09, spot.x * 0.14 + floor(board) * 0.37, 6.0)).rgb;
	ALBEDO = wood * vec3(0.55, 0.42, 0.32) * (0.75 + 0.25 * fract(sin(floor(board) * 12.9) * 43.7)) * (1.0 - smoothstep(0.95, 0.99, edge) * 0.85);
	ROUGHNESS = 0.75;
}
