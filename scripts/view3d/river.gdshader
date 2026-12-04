// Nehir suyu: akış yönünde (UV.y) kayan dalgalar. Donuk değil, gökyüzünü yansıtır.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep_color : source_color = vec3(0.03, 0.17, 0.24);
uniform vec3 bank_color : source_color = vec3(0.09, 0.27, 0.27);

void fragment() {
	vec2 flow = vec2(UV.x * 0.9, UV.y / 38.0);
	vec3 a = texture(waves, flow - vec2(0.0, TIME * 0.22)).rgb;
	vec3 b = texture(waves, flow * 2.3 - vec2(0.05, TIME * 0.41)).rgb;
	vec2 slope = (a.xy + b.xy - 1.0) * 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	ALBEDO = mix(deep_color, bank_color, smoothstep(0.25, 0.85, abs(UV.x)));
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
