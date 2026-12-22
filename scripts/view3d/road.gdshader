shader_type spatial;
// Yol yüzeyi (KURALLAR §91): asfalt ya da toprak yol, banket ve dolgu yamacı; doku yoktur, desen dünya konumundan üretilir.
// UV.x: yol ortasından uzaklık (-1 … 1 yolun kenarı, ötesi dolgu yamacı), UV.y: yol boyunca uzaklık (birim; eksi: çizgisiz).
// Uzakta arazi ağı kabalaşıp yolun üstüne taşar; köşeler bu yüzden bakış doğrultusunda kameraya biraz yaklaştırılır:
// ekrandaki yer değişmez, yalnız derinlik sınamasını kazanır.
render_mode skip_vertex_transform, cull_disabled;

uniform bool paved = true;
uniform bool wet = false;
uniform bool motorway = false;       // bölünmüş yol: ortada refüj, her yönde iki şerit (KURALLAR §172)
uniform float dash_period = 22.0;    // kesikli çizginin tekrar boyu (birim)
uniform float half_width = 7.5;      // birim
uniform vec2 pull = vec2(0.002, 0.022);     // yakında ve uzakta uzaklığın bu payı kadar öne
uniform vec2 pull_range = vec2(650.0, 1900.0);   // arazi ağının kabalaşmaya başladığı ve iyice kabalaştığı uzaklık
uniform vec3 asphalt : source_color = vec3(0.21, 0.21, 0.21);
uniform vec3 dirt : source_color = vec3(0.47, 0.40, 0.29);
uniform vec3 bank : source_color = vec3(0.36, 0.36, 0.21);

varying vec3 ground_pos;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	ground_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX *= 1.0 - mix(pull.x, pull.y, smoothstep(pull_range.x, pull_range.y, length(VERTEX)));
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float across = abs(UV.x);
	float big = noise(ground_pos.xz * 0.05);
	float fine = noise(ground_pos.xz * 0.9);
	float near = 1.0 - smoothstep(0.5, 2.0, length(fwidth(ground_pos)));   // ince desen uzakta silinir
	vec3 soil = dirt * (0.82 + big * 0.28 + (fine - 0.5) * 0.18 * near);
	vec3 color = soil;
	if (paved) {
		bool marked = UV.y >= 0.0;   // kavşak yamasında çizgi yok
		vec3 road = asphalt * (0.88 + big * 0.22 + (fine - 0.5) * 0.14 * near);
		road *= 1.0 - 0.13 * (1.0 - smoothstep(0.0, 0.16, abs(across - 0.45)));   // teker izi
		float edge_line = 1.0 - smoothstep(0.018, 0.034, abs(across - 0.80));
		float dash = step(fract(UV.y / dash_period), 0.4) * (1.0 - smoothstep(0.016, 0.032, across));
		if (motorway) {
			// Refüj (beton bariyerli orta şerit), iki yanında sürekli çizgi, her yönde şerit ayıran kesikli çizgi.
			dash = step(fract(UV.y / dash_period), 0.4) * (1.0 - smoothstep(0.012, 0.026, abs(across - 0.45)));
			float inner = 1.0 - smoothstep(0.012, 0.026, abs(across - 0.11));
			dash = max(dash, inner);
			road *= 1.0 - 0.10 * (1.0 - smoothstep(0.0, 0.1, abs(across - 0.28))) - 0.10 * (1.0 - smoothstep(0.0, 0.1, abs(across - 0.62)));
			road = mix(road, vec3(0.50, 0.50, 0.47) * (0.9 + fine * 0.2), 1.0 - smoothstep(0.045, 0.065, across));
		}
		road = mix(road, vec3(0.62, 0.61, 0.56), max(edge_line, dash) * (0.55 + fine * 0.3) * float(marked));
		color = mix(road, soil, smoothstep(0.86, 0.93, across + (fine - 0.5) * 0.08));
	} else {
		float rut = 1.0 - smoothstep(0.0, 0.2, abs(across - 0.48));
		color *= 1.0 - 0.2 * rut;
		color = mix(color, bank * (0.8 + big * 0.4), (1.0 - smoothstep(0.0, 0.22, across)) * smoothstep(0.35, 0.7, big) * 0.7);   // ortada ot
	}
	vec3 grass = bank * (0.75 + big * 0.5 + (fine - 0.5) * 0.2);
	color = mix(color, grass, smoothstep(0.98, 1.35, across + (fine - 0.5) * 0.25));
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	if (wet) {
		float film = (0.55 + 0.45 * smoothstep(0.3, 0.65, big)) * (1.0 - smoothstep(0.86, 1.32, across));
		ALBEDO *= 1.0 - 0.33 * film;
		ROUGHNESS = mix(0.95, paved ? 0.21 : 0.45, film);
		SPECULAR += 0.34 * film;
	}
}
