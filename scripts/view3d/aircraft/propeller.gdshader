shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float blades = 3.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(fwidth(r), 0.015);
	float mask = smoothstep(0.12, 0.23, r) * (1.0 - smoothstep(0.94 - aa, 1.0, r));
	// Dönüşü modelden al. Uzakta tek tek pal izlerini yumuşat.
	float angle = atan(p.x, p.y + 0.00001);
	float sweep = pow(0.5 + 0.5 * cos(blades * angle), 3.0);
	float contrast = 1.0 - smoothstep(0.08, 0.35, aa);
	ALBEDO = vec3(0.035, 0.043, 0.052);
	ALPHA = mask * (0.032 * blades + 0.22 * mix(0.3125, sweep, contrast));
}
