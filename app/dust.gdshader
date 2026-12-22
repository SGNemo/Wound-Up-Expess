shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// Staub, der im Licht glimmt. Jedes Korn treibt auf eigener Bahn um seinen Platz.
uniform float clock = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.78, 0.5);
varying float glint;

void vertex() {
	float seed = INSTANCE_CUSTOM.x * 6.2832;
	float pace = 0.12 + 0.16 * INSTANCE_CUSTOM.y;
	vec3 drift = vec3(sin(clock * pace + seed), 0.6 * sin(clock * pace * 0.7 + seed * 2.3), cos(clock * pace * 0.8 + seed * 1.7)) * INSTANCE_CUSTOM.z;
	vec4 at = VIEW_MATRIX * (MODEL_MATRIX * vec4(drift, 1.0));
	float size = length(MODEL_MATRIX[1].xyz);
	at.xy += VERTEX.xy * size * (0.5 + INSTANCE_CUSTOM.y);
	POSITION = PROJECTION_MATRIX * at;
	float turn = sin(clock * (0.5 + INSTANCE_CUSTOM.y) + seed * 3.0);
	glint = INSTANCE_CUSTOM.w * (0.35 + 0.65 * turn * turn);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.1, 0.5, distance(UV, vec2(0.5)));
	ALBEDO = color * edge * edge * glint;
}
