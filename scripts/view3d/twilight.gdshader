shader_type sky;

uniform vec3 sun_dir;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform float cover;
uniform float flash;
uniform bool dawn;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float clear = 1.0 - cover;
	float d = length(EYEDIR - sun_dir);
	float facing = pow(max(0.0, dot(EYEDIR, sun_dir)), 3.0);
	vec3 amber = dawn ? vec3(1.0, 0.51, 0.23) : vec3(1.0, 0.26, 0.075);
	vec3 cool = dawn ? vec3(0.15, 0.31, 0.58) : vec3(0.105, 0.105, 0.31);
	vec3 high = mix(zenith, cool, clear * 0.68);
	vec3 low = mix(horizon, amber, clear * (0.24 + 0.54 * facing));
	vec3 air = mix(low, high, 1.0 - exp(-h * 3.6));
	// Sıcak ufuk kuşağı, yukarıda soğuyan pus ve güneş halesi.
	float band = exp(-abs(h - 0.12) * 9.0);
	air += clear * band * mix(vec3(0.10, 0.04, 0.10), amber * 0.23, facing);
	air += amber * clear * (0.42 * exp(-d * 4.8) + 0.55 * exp(-d * 21.0));
	air *= 1.0 + min(EYEDIR.y, 0.0) * 0.86;
	if (!AT_CUBEMAP_PASS) {
		float disc = 1.0 - smoothstep(0.013, 0.016, d);
		air += vec3(4.0, 2.95, 1.75) * disc * clear;
	}
	COLOR = mix(air, vec3(0.64, 0.72, 0.92), flash * 0.64);
}
