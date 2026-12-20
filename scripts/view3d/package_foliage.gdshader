shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D foliage : repeat_enable, filter_linear_mipmap;
uniform sampler2D leaf_card : filter_linear_mipmap, repeat_disable;
varying vec3 local;
varying float detail;
varying vec3 weights;
varying float up;

float sample_leaves(vec3 point) {
	return dot(weights, vec3(texture(foliage, point.yz).r,
		texture(foliage, point.xz).r, texture(foliage, point.xy).r));
}

void vertex() {
	local = VERTEX;
	vec3 n = NORMAL * NORMAL;
	weights = n * n / max(dot(n, n), 0.001);
	up = NORMAL.y;
	detail = 1.0 - smoothstep(70.0, 350.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (UV.x > 1.5) {
		// Yaprak kartı: dokunun saydam yeri atılır; iki yüzü de tacın ışığını alır.
		vec4 card = texture(leaf_card, UV2);
		if (card.a < 0.42) {
			discard;
		}
		if (!FRONT_FACING) {
			NORMAL = -NORMAL;
		}
		tint *= mix(0.55, 1.12, card.r) * mix(0.6, 1.0, smoothstep(-0.7, 0.45, up)) * 0.86;
	} else if (detail > 0.0) {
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
			tint *= mix(vec3(1.0), mix(vec3(0.36,0.42,0.34), vec3(1.18,1.14,0.96), lit), detail);
			NORMAL = normalize(NORMAL + vec3(leaf - 0.5, cluster - 0.5, 0.0) * (1.6 * detail));
		}
	}
	if (UV.x >= 0.5 && UV.x < 1.5) {
		// Uzakta da taç düz renk kalmaz: iri yaprak kümeleri açık/koyu lekeler verir, tacın altı gölgede kalır.
		float patch = sample_leaves(local * 0.11);
		float far_shade = mix(0.5, 1.08, smoothstep(0.3, 0.66, patch)) * mix(0.55, 1.0, smoothstep(-0.7, 0.45, up));
		tint *= mix(far_shade, mix(0.72, 1.0, smoothstep(-0.7, 0.45, up)), detail) * 0.82;
	}
	ALBEDO = tint;
	ROUGHNESS = 0.94;
}
