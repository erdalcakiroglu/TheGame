shader_type spatial;
render_mode cull_back;
// Uçak boyası: panel çizgileri, panelden panele hafif ton farkı. UV metre cinsindendir.
// İsabet izleri (KURALLAR §48): her iz gövde ölçeğinde bir nokta ve yarıçaptır. İzin çevresi yanık
// renginde, içi kurumla kararır; kurum uçuşta biraz geriye (+Z, kuyruk) uzar. pits > 0 iken izde
// küçük şarapnel delikleri (koyu noktalar) belirir; burn > 0 iken izin ortasında seyrek kor parlar.
// Yapı bozulmaz: boya dışında hiçbir şey değişmez.

uniform vec3 paint : source_color = vec3(0.62, 0.65, 0.68);
uniform vec2 panel_size = vec2(0.62, 0.46);
uniform float line_width = 0.007;
uniform float line_dark = 0.38;
uniform float roughness = 0.42;
uniform float metallic = 0.2;
uniform float specular = 0.5;
uniform float ao_strength = 0.0;   // köşe rengindeki pişmiş ortam kapanması (Blender modeli); 0: kullanılmaz

uniform vec4 hits[6];          // xyz: iz merkezi (gövde ölçeği, metre), w: yarıçap
uniform int hit_count = 0;
uniform float pits = 0.0;      // 0–1: şarapnel deliklerinin yoğunluğu
uniform float burn = 0.0;      // 0–1: kor parıltısı

varying vec3 body_pos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void vertex() {
	body_pos = VERTEX;   // parçalar gövdeyle aynı koordinatta kurulur
}

void fragment() {
	vec2 cell = UV / panel_size;
	vec2 edge = (0.5 - abs(fract(cell) - 0.5)) * panel_size;
	vec2 soft = max(fwidth(UV), vec2(0.0005));
	// Her ekseni ayrı süz. Eğik yüzeylerde çizgi piksel büyüdükçe kalınlaşmasın.
	vec2 line = 1.0 - smoothstep(vec2(line_width) - soft * 0.5, vec2(line_width) + soft * 0.5, edge);
	line *= 1.0 - smoothstep(vec2(line_width), vec2(line_width * 5.0), soft);
	float strength = max(line.x, line.y);
	float panel = 1.0 - smoothstep(0.08, 0.5, max(soft.x / panel_size.x, soft.y / panel_size.y));
	float tone = 1.0 + (hash(floor(cell)) - 0.5) * 0.09 * panel;
	// Koyu boyada yakın plan ayrıntısını koru. Açık yüzeyleri ve uzaktaki silueti değiştirme.
	float footprint = max(soft.x, soft.y);
	float dark_paint = 1.0 - smoothstep(0.055, 0.28, dot(paint, vec3(0.2126, 0.7152, 0.0722)));
	float detail = dark_paint * (1.0 - smoothstep(0.006, 0.026, footprint));
	vec3 color = paint * tone * (1.0 - strength * (line_dark + 0.09 * detail)) * mix(1.0, COLOR.r, ao_strength);
	float rough = roughness + mix(0.05, hash(floor(cell) + 7.0) * 0.10, panel) + strength * 0.15;
	// Boya dokusu modele bağlıdır. Piksel başına düşen alan arttıkça önce ince doku kaybolur.
	float pixel = max(length(dFdx(body_pos)), length(dFdy(body_pos)));
	if (pixel < 0.06) {
		float finish = (noise3(body_pos * 5.0) - 0.5) * (1.0 - smoothstep(0.018, 0.06, pixel));
		color *= 1.0 + finish * 0.055;
		rough += finish * 0.11;
		if (pixel < 0.009) {
			rough += (noise3(body_pos * 48.0) - 0.5) * 0.09 * (1.0 - smoothstep(0.003, 0.009, pixel));
		}
	}
	// Panel kenarındaki bağlantı noktalarını yalnız yakından göster.
	if (footprint < 0.026) {
		vec2 spacing = panel_size / max(round(panel_size / 0.115), vec2(1.0));
		vec2 along = (fract(UV / spacing) - 0.5) * spacing;
		float d = min(length(vec2(edge.x - 0.023, along.y)), length(vec2(edge.y - 0.023, along.x)));
		float fade = 1.0 - smoothstep(0.004, 0.026, footprint);
		float rim = (1.0 - smoothstep(0.006 - footprint * 0.5, 0.006 + footprint * 0.5, d)) * fade;
		float head = (1.0 - smoothstep(0.003 - footprint * 0.5, 0.003 + footprint * 0.5, d)) * fade;
		color *= 1.0 - 0.32 * rim + 0.26 * head + detail * (0.21 * head - 0.09 * rim);
		rough = mix(rough, roughness * 0.72, head);
	}
	float metal = metallic;
	vec3 glow = vec3(0.0);

	if (hit_count > 0) {
		float grain = noise3(body_pos * 6.0) * 0.6 + noise3(body_pos * 17.0) * 0.4;
		float soot = 0.0;
		float scorch = 0.0;
		float pit = 0.0;
		float ember = 0.0;
		for (int i = 0; i < 6; i++) {
			if (i >= hit_count) {
				break;
			}
			vec4 h = hits[i];
			vec3 off = body_pos - h.xyz;
			vec3 trail = vec3(off.x, off.y, off.z > 0.0 ? off.z * 0.6 : off.z);
			float spread = length(trail) / h.w + (grain - 0.5) * 0.5;
			soot = max(soot, 1.0 - smoothstep(0.45, 1.0, spread));
			scorch = max(scorch, 1.0 - smoothstep(0.8, 1.35, spread));
			ember = max(ember, 1.0 - smoothstep(0.05, 0.25, spread));
			pit = max(pit, 1.0 - smoothstep(0.9, 1.5, length(off) / h.w));
		}
		// Şarapnel delikleri: izin çevresinde küçük koyu noktalar
		float dots = smoothstep(0.78, 0.82, noise3(body_pos * 38.0)) * pit * pits;
		color = mix(color, vec3(0.24, 0.16, 0.09), scorch * 0.45);
		color = mix(color, vec3(0.03, 0.028, 0.026), soot * 0.85);
		color = mix(color, vec3(0.01), dots);
		rough = mix(rough, 0.9, soot);
		metal *= 1.0 - soot;
		float flicker = smoothstep(0.66, 0.74, noise3(body_pos * 16.0 + vec3(0.0, TIME * 0.7, TIME * 0.4)));
		glow = vec3(1.0, 0.32, 0.05) * burn * ember * flicker * (1.2 + 0.5 * sin(TIME * 11.0 + grain * 20.0));
	}

	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.0, 1.0);
	METALLIC = metal;
	SPECULAR = specular;
	EMISSION = glow;
}
