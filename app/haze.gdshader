shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Qualm: weiche Schwaden, die sich zur Kamera drehen. Alle eines Raums in einem Zeichenaufruf.
// Ohne TIME: Die Uhr kommt aus haze.gd, damit im kleinen Fenster nichts extra läuft.

uniform sampler2D puffs : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 color : source_color = vec3(0.42, 0.34, 0.27);
uniform float density = 0.5;
uniform float clock = 0.0;

varying flat vec2 corner;
varying float strength;

void vertex() {
	// INSTANCE_CUSTOM: Schwade, Phase, Steigtempo (0 = wabert nur), Deckkraft
	float phase = INSTANCE_CUSTOM.y * 6.2832;
	float grow = 1.0;
	vec3 drift = vec3(sin(clock * 0.11 + phase), sin(clock * 0.17 + phase * 2.0) * 0.25, 0.0) * 0.35;
	strength = INSTANCE_CUSTOM.w * (0.8 + 0.2 * sin(clock * 0.23 + phase * 3.0));
	if (INSTANCE_CUSTOM.z > 0.0) {
		float life = fract(clock * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.y);
		grow = 0.35 + 0.95 * life;
		drift = vec3(sin(life * 4.0 + phase) * 0.12, life * 1.7, 0.0);
		strength = INSTANCE_CUSTOM.w * smoothstep(0.0, 0.15, life) * (1.0 - life);
	}
	float scale = length(MODELVIEW_MATRIX[1].xyz);
	vec4 middle = MODELVIEW_MATRIX * vec4(drift, 1.0);
	float turn = phase + clock * 0.03;
	vec2 spun = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	POSITION = PROJECTION_MATRIX * (middle + vec4(spun * scale * grow, 0.0, 0.0));
	corner = vec2(mod(INSTANCE_CUSTOM.x, 2.0), floor(INSTANCE_CUSTOM.x / 2.0)) * 0.5;
}

void fragment() {
	vec4 puff = texture(puffs, corner + UV * 0.5);
	ALBEDO = color * (0.6 + 0.4 * puff.rgb);
	ALPHA = puff.a * density * strength;
}
