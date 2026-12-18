shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

uniform float wet = 0.0;
varying vec3 tint;

void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float pool = max(0.0, 1.0 - dot(p, p));
	float streak = exp(-28.0 * p.x * p.x) * max(0.0, 1.0 - abs(p.y));
	ALBEDO = tint;
	ALPHA = pool * pool * (0.16 + 0.42 * wet * streak);
}
