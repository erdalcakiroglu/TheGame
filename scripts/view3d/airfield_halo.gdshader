shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, skip_vertex_transform;
varying vec3 tint;

void vertex() {
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	float diameter = INSTANCE_CUSTOM.w * clamp(-center.z / 400.0, 1.0, 2.4);
	VERTEX = center + vec3(VERTEX.xy * diameter, 0.0);
	tint = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint;
	ALPHA = 0.54 * pow(max(1.0 - r, 0.0), 2.7);
}
