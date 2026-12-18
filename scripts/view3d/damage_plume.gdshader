shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform bool flame = false;
instance uniform float age = 0.0;
instance uniform float seed = 0.0;
instance uniform vec4 tint = vec4(1.0);

void vertex() {
	// Kameraya dönük yüzey, üstten bakışta da görünür.
	vec3 extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= extent;
}

float hash21(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
		mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	vec2 q = p * (flame ? vec2(3.6, 3.0) : vec2(2.4, 4.8)) + seed;
	q.y -= age * (flame ? 3.4 : 0.55);
	float n = noise2(q) * 0.56 + noise2(q * 2.15 + 11.7) * 0.29 + noise2(q * 4.6) * 0.15;
	if (flame) {
		float x = p.x + sin(p.y * 8.0 - age * 5.0 + seed) * p.y * 0.16;
		float heat = 1.0 - p.y * 1.14 - abs(x) * 0.94 + (n - 0.55) * 1.55;
		float mask = smoothstep(0.0, 0.15, p.y) * (1.0 - smoothstep(0.79, 1.0, p.y));
		mask *= 1.0 - smoothstep(0.68, 0.99, abs(p.x));
		vec3 hot = mix(vec3(0.95, 0.036, 0.002), vec3(1.6, 0.38, 0.015), smoothstep(0.08, 0.52, heat));
		ALBEDO = mix(hot, vec3(2.2, 1.6, 0.48), smoothstep(0.53, 1.02, heat));
		ALPHA = mask * smoothstep(0.03, 0.24, heat) * tint.a;
	} else {
		float r = length(UV - vec2(0.5)) * 2.0;
		float density = 1.0 - smoothstep(0.18, 0.98, r + (n - 0.5) * 0.62);
		ALBEDO = tint.rgb * (0.45 + n * 0.9 + p.y * 0.36);
		ALPHA = tint.a * density * (1.0 - smoothstep(0.82, 1.0, r));
	}
}
