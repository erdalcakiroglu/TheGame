shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform float phase;
uniform float speed;

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float y = UV.y;
	float flow = y * 95.0 - phase * 5.0;
	float ripple = sin(flow + sin(x * 21.0)) * sin(1.7 * flow - x * 16.0);
	float edge = abs(x - (0.18 + y * 0.74 + ripple * 0.02));
	float bow = 1.0 - smoothstep(0.0, 0.07 + y * 0.08, edge);
	float stern = smoothstep(0.42, 0.52, y) * (1.0 - smoothstep(0.0, 0.34, x));
	ALBEDO = vec3(0.64, 0.92, 0.97);
	ALPHA = speed * (bow + stern) * (0.38 + ripple * 0.26) * smoothstep(0.0, 0.12, y) * (1.0 - smoothstep(0.53, 1.0, y));
}
