shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

varying float along;

void vertex() {
	along = clamp(0.5 + VERTEX.y / 40.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.68, 0.82, 1.0);
	ALPHA = 0.16 * along * smoothstep(0.0, 0.2, dot(NORMAL, VIEW));
}
