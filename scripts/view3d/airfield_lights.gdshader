shader_type spatial;
render_mode unshaded;

uniform float intensity = 1.0;

void fragment() {
	// Birleştirilmiş ağdaki her lamba kendi rengini taşır.
	vec3 linear_rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), COLOR.rgb));
	ALBEDO = linear_rgb * intensity;
}
