// 3D denemesi: deniz. İki yöne akan dalga dokusu; sığ yerde saydamlaşır, kıyıda köpürür.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear;
uniform vec3 deep_color : source_color = vec3(0.012, 0.09, 0.16);
uniform vec3 shallow_color : source_color = vec3(0.05, 0.36, 0.40);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 a = world.xz / 170.0 + vec2(TIME * 0.012, TIME * 0.007);
	vec2 b = world.xz / 61.0 - vec2(TIME * 0.018, -TIME * 0.011);
	NORMAL_MAP = normalize(texture(waves, a).rgb + texture(waves, b).rgb - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.55;
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float water_depth = max(0.0, VERTEX.z - behind.z / behind.w);
	float deep = smoothstep(0.0, 28.0, water_depth);
	float foam = (1.0 - smoothstep(0.0, 2.2, water_depth)) * (0.6 + 0.4 * sin(water_depth * 2.2 - TIME * 1.6));
	ALBEDO = mix(mix(shallow_color, deep_color, deep), vec3(0.85, 0.9, 0.9), clamp(foam, 0.0, 1.0));
	ALPHA = clamp(0.35 + smoothstep(0.0, 14.0, water_depth) * 0.63 + foam, 0.0, 1.0);
	ROUGHNESS = mix(0.07, 0.6, clamp(foam, 0.0, 1.0));
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
