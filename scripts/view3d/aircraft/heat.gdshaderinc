instance uniform float flow_time = 0.0;
uniform vec3 extent;
varying vec3 gas_pos;

void vertex() {
	gas_pos = VERTEX / extent;
}

void fragment() {
	float t = gas_pos.y + 0.40;
	float edge = smoothstep(0.0, 0.65, dot(NORMAL, VIEW));
	float mask = edge * smoothstep(-0.02, 0.08, t) * (1.0 - smoothstep(0.15, 0.9, t));
	float phase = 24.0 * t - flow_time * 8.0;
	vec2 swirl = sin(vec2(phase, phase * 1.37) + gas_pos.xz * 9.0 + sin(phase * 0.7 + gas_pos.zx * 6.0));
	float warmth = (0.12 + 0.035 * swirl.x) * (1.0 - smoothstep(0.0, 0.48, t));
	vec3 tint = vec3(1.0, 0.52, 0.24);
#ifdef HEAT_REFRACTION
	vec2 offset = swirl * 1.7 / VIEWPORT_SIZE;
	ALBEDO = mix(texture(background, SCREEN_UV + offset).rgb, tint, warmth);
	ALPHA = mask * 0.76;
#else
	ALBEDO = tint;
	ALPHA = mask * warmth;
#endif
}
