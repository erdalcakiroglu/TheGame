shader_type sky;

uniform vec3 moon_dir;
uniform float cover;
uniform float flash;

float random_cell(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 horizon = mix(vec3(0.049, 0.079, 0.15), vec3(0.076, 0.095, 0.13), cover);
	vec3 sky_color = mix(horizon, vec3(0.003, 0.008, 0.029), 1.0 - exp(-5.0 * h));
	sky_color *= 1.0 + min(EYEDIR.y, 0.0) * 0.8;
	float d = length(EYEDIR - moon_dir);
	float light = 1.0 - cover * 0.93;
	sky_color += vec3(0.12, 0.19, 0.36) * light / (1.0 + 310.0 * d * d);
	sky_color += vec3(0.022, 0.036, 0.052) * light * exp(-abs(h - 0.045) * 18.0);
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		// Stereographic coordinates keep stars fixed across the panorama seam.
		vec2 grid = EYEDIR.xz * (105.0 / (1.0 + h));
		float seed = random_cell(floor(grid));
		vec2 center = 0.2 + 0.6 * fract(seed * vec2(83.0, 179.0));
		float power = pow(smoothstep(0.86, 1.0, seed), 3.0);
		float radius = length(fract(grid) - center);
		float star = 1.0 - smoothstep(0.0, 0.07 + 0.058 * power, radius);
		vec3 tint = mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.84, 0.62), fract(seed * 177.4));
		sky_color += tint * star * power * smoothstep(0.06, 0.30, h)
			* smoothstep(0.025, 0.18, d) * light * light;
		float disc = 1.0 - smoothstep(0.016, 0.018, d);
		float limb = sqrt(max(0.0, 1.0 - d * d / 0.000324));
		sky_color += vec3(1.0, 1.09, 1.24) * disc * light * (0.58 + 0.71 * limb);
	}
	COLOR = mix(sky_color, vec3(0.51, 0.63, 0.83), flash * 0.56);
}
