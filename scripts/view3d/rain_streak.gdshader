shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform vec3 fall;
uniform float strength = 0.49;
varying float opacity;

void vertex() {
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	vec3 down = mat3(VIEW_MATRIX) * fall;
	vec3 side = cross(down, normalize(center));
	float span = length(side);
	float scale = length(MODEL_MATRIX[0].xyz);
	VERTEX = center + scale * (side * VERTEX.x / max(span, 0.05) - down * VERTEX.y);
	float dist = length(center);
	opacity = smoothstep(15.0, 65.0, dist) * (1.0 - smoothstep(150.0, 275.0, dist));
	opacity *= smoothstep(0.02, 0.3, span);
}

void fragment() {
	float profile = 1.0 - smoothstep(0.08, 0.5, abs(UV.x - 0.5));
	float tail = smoothstep(0.0, 0.86, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	ALBEDO = vec3(0.59, 0.72, 0.88);
	ALPHA = opacity * profile * tail * strength;
}
