// Keşfedilmemiş alanın örtüsü: sis karelerinden okunur, kenarı yumuşar ve yavaşça dalgalanır.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D cells : filter_linear, repeat_disable;
uniform sampler2D mist : repeat_enable, filter_linear_mipmap;
uniform vec2 extent;
uniform vec4 tint : source_color;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_position.xz;
	vec2 wind = vec2(2.5, 0.9) * TIME;
	float broad = texture(mist, (at - wind) / 810.0).r;
	float fine = texture(mist, (at.yx - wind.yx * 1.4) / 245.0).r;
	float cloud = mix(broad, fine, 0.3);
	vec2 uv = at / extent;
	vec2 pixel = 1.0 / vec2(textureSize(cells, 0));
	uv += (vec2(broad, fine) - 0.5) * pixel * 0.55;
	vec2 dx = vec2(pixel.x * 0.55, 0.0);
	vec2 dy = vec2(0.0, pixel.y * 0.55);
	float covered = 0.4 * texture(cells, uv).r;
	covered += 0.15 * (texture(cells, uv + dx).r + texture(cells, uv - dx).r
		+ texture(cells, uv + dy).r + texture(cells, uv - dy).r);
	ALBEDO = tint.rgb * (0.72 + 0.45 * cloud);
	// Vadilerde yoğun, sırtların üstünde ince pus.
	float density = 1.0 - 0.93 * smoothstep(48.0, 145.0, world_position.y + (broad - 0.5) * 36.0);
	ALPHA = tint.a * smoothstep(0.0, 1.0, covered) * (0.65 + 0.35 * cloud) * density;
}
