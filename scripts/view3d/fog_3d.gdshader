// Keşfedilmemiş alanın örtüsü: sis karelerinden okunur, kenarı yumuşar ve yavaşça dalgalanır.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D cells : filter_linear, repeat_disable;
uniform vec2 extent;
uniform vec4 tint : source_color;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_position.xz;
	vec2 drift = vec2(sin(at.y * 0.045 + TIME * 0.35), cos(at.x * 0.04 - TIME * 0.28)) * 7.0;
	float covered = texture(cells, (at + drift) / extent).r;
	float cloud = 0.5 + 0.25 * sin(at.x * 0.019 + at.y * 0.007 + TIME * 0.22) + 0.25 * sin(at.y * 0.023 - TIME * 0.17);
	ALBEDO = tint.rgb * (0.82 + 0.3 * cloud);
	ALPHA = tint.a * smoothstep(0.2, 0.8, covered);
}
