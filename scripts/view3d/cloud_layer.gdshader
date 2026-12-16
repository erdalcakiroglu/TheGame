shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform vec2 drift;
uniform vec3 sun_dir;
uniform vec3 tint : source_color;
uniform float cover;
uniform float shade;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_map, SCREEN_UV).r;
	vec4 eye = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * normalize(eye.xyz);
	bool sky = depth <= 0.000001;
	vec3 origin = CAMERA_POSITION_WORLD;
	if (!sky) {
		origin += mat3(INV_VIEW_MATRIX) * (eye.xyz / eye.w);
	}
	vec3 dir = sky ? ray : sun_dir;
	vec2 uv = (origin.xz + dir.xz * (1450.0 - origin.y) / max(dir.y, 0.045) - drift) / 4400.0;
	float broad = texture(pattern, uv).r;
	// Küçük kümeler ana örtüden hızlı sürüklenir. Gölgeler aynı deseni izler.
	vec2 shear = (drift * 0.72 + vec2(-drift.y, drift.x) * 0.18) / 4400.0;
	float fine = texture(pattern, uv * 3.7 - shear).r;
	float mass = broad * 0.76 + fine * 0.24;
	float threshold = 0.56 - cover * 0.34;
	float density = smoothstep(threshold, threshold + 0.26, mass);
	if (sky) {
		float silver = pow(max(0.0, dot(ray, sun_dir)), 12.0);
		vec2 light_step = sun_dir.xz * 0.022;
		float sunward = textureLod(pattern, uv + light_step, 1.5).r;
		float upper = textureLod(pattern, uv * 0.61 + shear * 0.5 + vec2(0.37, 0.12), 2.0).r;
		float wisps = textureLod(pattern, uv * 9.2 - shear * 2.1, 1.0).r;
		float relief = clamp((broad - sunward) * 1.65, -0.22, 0.23);
		float billow = smoothstep(threshold, threshold + 0.26, mass + (wisps - 0.5) * 0.13);
		float veil = smoothstep(0.38, 0.72, upper) * cover * 0.54;
		float rim = (1.0 - billow) * silver;
		float haze = 1.0 - smoothstep(0.02, 0.36, ray.y);
		vec3 base = mix(vec3(1.0), vec3(0.72, 0.79, 0.88), billow * cover);
		vec3 lit = base * (0.83 + fine * 0.28 + relief + (wisps - 0.5) * 0.17);
		ALBEDO = tint * mix(lit + silver * 0.32 + rim * 0.75, vec3(0.94), haze * 0.72);
		ALBEDO += tint * (0.12 + upper * 0.32) * cover;
		ALPHA = (billow + veil * (1.0 - billow)) * smoothstep(0.02, 0.22, ray.y) * 0.91;
	} else {
		ALBEDO = vec3(0.004, 0.01, 0.023);
		ALPHA = density * shade * (1.0 - smoothstep(2200.0, 8000.0, -eye.z / eye.w));
	}
}
