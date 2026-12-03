// Sisin görünümü: kare kare sis haritasını yumuşatır, kenarını gürültüyle dalgalandırır.
// Yalnızca görünümdür; neyin görüldüğüne FogSystem karar verir.
shader_type canvas_item;

uniform vec2 cells = vec2(86.0, 86.0);

// sin() kullanmayan karma: bazı ekran kartlarında sin tabanlı karma kare izleri bırakır.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));   // katmanlar döndürülür: ızgara yönü belli olmaz
	return noise(p) * 0.55 + noise(turn * p * 2.3) * 0.3 + noise(turn * turn * p * 5.1) * 0.15;
}

void fragment() {
	vec2 cell = UV * cells;
	vec2 drift = vec2(TIME * 0.12, TIME * 0.05);
	vec2 warp = vec2(clouds(cell * 0.35 + drift), clouds(cell * 0.35 + 17.0 - drift)) - 0.5;
	vec2 uv = UV + warp * 3.0 / cells;
	float cover = 0.0;
	vec4 tint = texture(TEXTURE, uv);
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			cover += texture(TEXTURE, uv + vec2(float(x), float(y)) * 0.6 / cells).a;
		}
	}
	cover /= 25.0;
	float puff = clouds(cell * 0.22 - drift * 0.6);
	COLOR = vec4(tint.rgb * (0.86 + 0.26 * puff), smoothstep(0.05, 0.75, cover) * 0.97);
}
