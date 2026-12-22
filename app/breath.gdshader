shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Kleine Rauchwolken der Figuren. Jede kennt nur ihren Anfang, den Rest rechnet die Grafikkarte.

uniform sampler2D puffs : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 color : source_color = vec3(0.62, 0.57, 0.52);
uniform float clock = 0.0;

varying flat vec2 corner;
varying float strength;

void vertex() {
	// INSTANCE_CUSTOM: Beginn, Dauer, Deckkraft, Zufall. Achse Y der Instanz = Wegstrecke.
	float life = (clock - INSTANCE_CUSTOM.x) / INSTANCE_CUSTOM.y;
	if (life < 0.0 || life >= 1.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
		strength = 0.0;
	} else {
		float slow = 1.0 - (1.0 - life) * (1.0 - life);
		float size = length(MODEL_MATRIX[0].xyz) * (0.3 + 1.2 * slow);
		vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * slow;
		at.y += 0.45 * life * life;
		at.x += 0.05 * sin(life * 5.0 + INSTANCE_CUSTOM.w * 6.28) * life;
		float turn = INSTANCE_CUSTOM.w * 6.28 + life * 0.8;
		vec2 spun = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
		POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(spun * size, 0.0, 0.0));
		strength = INSTANCE_CUSTOM.z * smoothstep(0.0, 0.08, life) * (1.0 - life) * (1.0 - life);
	}
	float pick = floor(INSTANCE_CUSTOM.w * 3.99);
	corner = vec2(mod(pick, 2.0), floor(pick / 2.0)) * 0.5;
}

void fragment() {
	vec4 puff = texture(puffs, corner + UV * 0.5);
	ALBEDO = color * (0.6 + 0.4 * puff.rgb);
	ALPHA = puff.a * strength;
}
