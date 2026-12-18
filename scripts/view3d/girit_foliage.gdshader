shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D foliage : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying float detail;
varying vec3 weights;

float sample_leaves(vec3 point) {
	return dot(weights, vec3(texture(foliage, point.yz).r,
		texture(foliage, point.xz).r, texture(foliage, point.xy).r));
}

void vertex() {
	local = VERTEX;
	vec3 n = NORMAL * NORMAL;
	weights = n * n / max(dot(n, n), 0.001);
	detail = 1.0 - smoothstep(70.0, 350.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (detail > 0.0) {
		if (UV.x < 0.5) {
			float bark = texture(foliage, local.xz * 0.63 + local.y * 0.024).r;
			tint *= mix(1.0, 0.48 + bark, detail);
		} else {
			float cluster = sample_leaves(local * 0.135);
			float leaf = sample_leaves(local * 0.49);
			float cover = leaf * 0.55 + cluster * 0.45;
			if (cover < 0.388 * detail) {
				discard;
			}
			float lit = smoothstep(0.35, 0.68, cover);
			tint *= mix(vec3(1.0), mix(vec3(0.34,0.42,0.32), vec3(1.92,1.73,1.42), lit), detail);
			NORMAL = normalize(NORMAL + vec3(leaf - 0.5, cluster - 0.5, 0.0) * (1.6 * detail));
		}
	}
	ALBEDO = tint;
	ROUGHNESS = 0.94;
}
