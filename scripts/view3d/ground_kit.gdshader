shader_type spatial;
render_mode cull_disabled;
// Yer nesnelerinin ortak malzemesi (2.0 YER-1, KURALLAR §42): beton, oluklu sac, boyalı metal, branda, cam,
// lastik, asfalt ve moloz. Doku yoktur; desen, nesnenin kök uzayındaki konumdan (metre) üretilir, böylece
// yan yana parçalar dikişsiz birleşir. Zemine yakın kir, yağmur izi, üst yüzeyde toz.
// Hasar: wear (0–1) yanık lekelerini büyütür; kırık parçanın üstü düzensiz bir çizgiyle silinir
// (ground_cut.gdshaderinc) ve kırık kenar kurumla kararır. Kırıkta görünen iç yüz koyu boyanır (cull_disabled).

#include "res://scripts/view3d/ground_cut.gdshaderinc"

const int PAINT = 0;
const int CONCRETE = 1;
const int SHEET = 2;      // oluklu sac
const int CANVAS = 3;
const int GLASS = 4;
const int RUBBER = 5;
const int ASPHALT = 6;
const int RUBBLE = 7;
const int CAMO = 8;       // üç tonlu kamuflaj boyası (taban: base; lekeler: camo_green, camo_dark)
const int EARTH = 9;      // otlu toprak örtü (sığınak tümseği, set): taban yeşil, yer yer açık toprak

uniform vec3 base : source_color = vec3(0.5);
uniform int surface = 0;
uniform float roughness = 0.8;
uniform float metallic = 0.0;
uniform float unit = 2.5;              // model birimi / metre
uniform mat4 to_root;                  // parçanın (dinlenme durumunda) kök uzayına dönüşümü
uniform vec3 rib_axis = vec3(0.0, 1.0, 0.0);   // oluklu sac: ağ uzayında oluklar bu eksen boyunca sıralanır
uniform float seed = 0.0;
uniform vec3 camo_green : source_color = vec3(0.30, 0.32, 0.19);
uniform vec3 camo_dark : source_color = vec3(0.14, 0.14, 0.13);
uniform float camo_scale = 1.1;        // leke boyu (metre)
uniform float wear = 0.0;              // 0–1 yanık, kurum
uniform bool damaged_base = false;
uniform vec4 damage_sites[4]; // üs koordinatları ve hasar yarıçapı
varying vec3 site_pos;

varying vec3 root_pos;     // metre
varying vec3 root_normal;
varying vec3 mesh_pos;     // metre
varying vec3 local_pos;   // ağ uzayı, model birimi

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

float fbm(vec3 p) {
	return noise3(p) * 0.55 + noise3(p * 2.03 + 17.0) * 0.3 + noise3(p * 4.1 + 41.0) * 0.15;
}

void vertex() {
	vec4 r = to_root * vec4(VERTEX, 1.0);
	site_pos = r.xyz;
	if (damaged_base) {
		for (int i = 0; i < 4; i++) {
			vec4 site = damage_sites[i];
			if (site.w > 0.0) {
				float dent = 1.0 - smoothstep(0.0, site.w, distance(site.xyz, r.xyz));
				VERTEX.y -= dent * min(max(r.y, 0.0) * 0.42, 4.5) / unit;
			}
		}
	}
	local_pos = VERTEX;
	root_pos = r.xyz / unit + vec3(seed);
	root_pos.y -= seed;
	root_normal = normalize(mat3(to_root) * NORMAL);
	mesh_pos = VERTEX / unit;
}

// Yükseklik alanından normal bükme (dokusuz kabartma): h ekran türevleriyle normale işlenir.
vec3 bump(vec3 n, vec3 view_pos, float h) {
	vec3 dpdx = dFdx(view_pos);
	vec3 dpdy = dFdy(view_pos);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	if (abs(det) < 1.0e-8) {
		return n;
	}
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	return normalize(abs(det) * n - grad);
}

uniform int yard = 0; // 1 depo, 2 komuta avlusu, 3 apron, 4 komuta çatısı
uniform float pad_half = 14.4;

float stripe(float d, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(d));
}

// Modelin yerel metre koordinatları. Boya da betonla birlikte aşınır.
vec3 yard_paint(vec3 concrete, vec2 p, float aa, float erosion) {
	vec2 q = p;
	float yellow = 0.0;
	float white = 0.0;
	float tracks = 0.0;
	if (yard == 4) {
		q = p + vec2(3.0, 0.35);
		float chevron = q.y - abs(q.x) * 0.55;
		white = stripe(abs(chevron + 0.4) - 0.49, 0.19, aa) * stripe(q.x, 1.95, aa);
		concrete *= 0.65 + 0.35 * smoothstep(2.5, 3.3, length(q));
	} else if (yard == 3) {
		// Üç park yerinin köşeleri ve kesikli arka sınır.
		q.x = mod(p.x + 23.5, 10.0) - 5.0;
		q.y -= 2.0;
		vec2 border = abs(q) - vec2(4.6, 8.7);
		white = stripe(max(border.x, border.y), 0.11, aa)
			* smoothstep(-2.3, -1.9, min(border.x, border.y));
		yellow = stripe(q.y - 8.7, 0.09, aa) * stripe(fract(q.x * 0.5) - 0.5, 0.28, aa * 0.5);
		tracks = stripe(abs(q.x) - 1.45, 0.24, aa + 0.22);
		if (p.x > 6.5) {
			return concrete;
		}
	} else {
		vec2 edge = vec2(1.0, 0.85) * pad_half - abs(p);
		white = stripe(min(edge.x, edge.y) - 0.65, 0.08, aa);
		if (yard == 1) {
			vec2 bay = abs(p - vec2(7.2, 5.1)) - vec2(3.8, 3.45);
			yellow = stripe(max(bay.x, bay.y), 0.11, aa);
			float lane = stripe(p.x - 1.65, 0.8, aa) * smoothstep(-2.0, -1.6, p.y);
			lane *= smoothstep(0.9, 1.2, edge.y);
			yellow = max(yellow, lane * stripe(fract((p.x + p.y) * 0.72) - 0.5, 0.23, aa));
			tracks = stripe(abs(p.x + 0.7) - 0.88, 0.22, aa + 0.18) * smoothstep(-3.0, 0.0, p.y);
		} else {
			vec2 court = abs(p - vec2(-1.2, 8.9)) - vec2(4.4, 1.95);
			yellow = stripe(max(court.x, court.y), 0.10, aa);
			float divider = stripe(abs(p.x + 1.2) - 1.45, 0.08, aa);
			white = max(white, divider * stripe(p.y - 8.9, 1.85, aa));
		}
	}
	float opacity = (1.0 - smoothstep(0.17, 0.46, aa)) * erosion;
	vec3 worn = concrete * (1.0 - tracks * 0.32);
	worn = mix(worn, vec3(0.65, 0.62, 0.49), white * opacity);
	return mix(worn, vec3(0.78, 0.45, 0.055), yellow * opacity);
}

void fragment() {
	// Kırık: cut_y üstü düzensiz bir çizgiyle silinir.
	float above = cut_above(local_pos);
	if (above > 0.0) {
		discard;
	}

	vec3 an = abs(root_normal);
	vec2 plane = an.y > max(an.x, an.z) ? root_pos.xz : (an.x > an.z ? root_pos.zy : root_pos.xy);
	float up = clamp(root_normal.y, 0.0, 1.0);
	float wall = 1.0 - up;
	float big = fbm(root_pos * 0.35);
	float grain = noise3(root_pos * 9.0);
	// Bir pikselin kapladığı genişlik (metre): ince desen uzakta titreşmesin diye silinir.
	float footprint = length(fwidth(root_pos));
	float detail = 1.0 - smoothstep(0.04, 0.12, footprint);
	float coarse = 1.0 - smoothstep(0.25, 0.6, footprint);

	vec3 color = base * (0.97 + big * 0.06);
	float rough = roughness;
	float metal = metallic;
	float height = 0.0;
	float dirt_share = 1.0;

	if (surface == CONCRETE || surface == RUBBLE) {
		// Kalıp izi: 3 x 1.5 m paneller, derzler; gözenek ve lekeler.
		vec2 cell = plane / vec2(3.0, 1.5);
		vec2 edge = (0.5 - abs(fract(cell) - 0.5)) * vec2(3.0, 1.5);
		float joint = 1.0 - smoothstep(0.015, 0.05, min(edge.x, edge.y));
		joint *= wall;   // üst yüzde (zemin) derz yok, plaka çizgileri aşağıda
		vec2 slab = plane / 6.0;
		vec2 slab_edge = (0.5 - abs(fract(slab) - 0.5)) * 6.0;
		joint = max(joint, (1.0 - smoothstep(0.02, 0.06, min(slab_edge.x, slab_edge.y))) * up);
		float tone = 0.93 + (hash3(vec3(floor(cell), seed)) - 0.5) * 0.08;
		float pores = smoothstep(0.72, 0.8, grain) * 0.18;
		float stain = smoothstep(0.6, 0.9, fbm(root_pos * 1.3 + 5.0)) * 0.12;   // yağ, su lekesi
		color *= tone * (1.0 - pores * detail) * (1.0 - stain);
		color *= 1.0 - joint * 0.35 * coarse;
		height = -joint * 0.02 * coarse + grain * 0.004 * detail;
		rough = max(rough, 0.88);
		if (yard != 0 && up > 0.95) {
			vec2 local = root_pos.xz - vec2(seed);
			color = yard_paint(color, local, max(0.015, footprint * 0.46),
				(0.48 + grain * 0.37) * (1.0 - joint * 0.55));
		}
		if (surface == RUBBLE) {
			color = mix(color, vec3(0.05, 0.045, 0.04), smoothstep(0.45, 0.8, big) * 0.6);
			height = grain * 0.03;
		}
	} else if (surface == SHEET) {
		// Trapez oluklu sac: 0.33 m adım; yer yer pas akıntısı.
		float along = dot(mesh_pos, rib_axis) / 0.33;
		float wave = abs(fract(along) - 0.5) * 2.0;
		height = smoothstep(0.25, 0.75, wave) * 0.035 * detail;
		color *= 0.96 + (wave - 0.5) * 0.18 * detail;
		// Sac bindirme şeritleri uzaktan tek tona karışır.
		float seam = stripe(fract(along / 6.0) - 0.5, 0.034, max(0.01, footprint * 0.25));
		color *= 1.0 - seam * coarse * 0.32;
		height += seam * coarse * 0.012;
		float rust = smoothstep(0.7, 0.95, fbm(vec3(root_pos.x * 2.5, root_pos.y * 0.3, root_pos.z * 2.5) + 9.0));
		color = mix(color, vec3(0.33, 0.21, 0.13), rust * 0.22);
		rough = mix(rough, 0.85, rust);
		metal *= 1.0 - rust;
	} else if (surface == CANVAS) {
		// Branda: kalın dokuma, kırışık gölgeleri.
		float weave = noise3(vec3(plane * 40.0, 0.0)) * detail;
		float folds = noise3(root_pos * vec3(0.8, 2.5, 0.8));
		color *= 0.9 + weave * 0.08 + folds * 0.1;
		height = folds * 0.02;
		rough = 0.95;
		metal = 0.0;
	} else if (surface == GLASS) {
		dirt_share = 0.35;
		color = base + vec3(0.02) * big;
	} else if (surface == RUBBER) {
		color = base * (0.85 + grain * 0.3);
		rough = 0.95;
		dirt_share = 1.0;
	} else if (surface == ASPHALT) {
		float stones = smoothstep(0.6, 0.85, grain) * 0.12 * detail;
		float patch = step(0.68, fbm(vec3(floor(plane / 4.0), seed))) * 0.12;
		color *= (1.0 + stones) * (1.0 - patch);
		height = grain * 0.004;
		rough = 0.93;
	} else if (surface == EARTH) {
		// Otlu toprak: iri öbekler, seyrek açık toprak, ince ot dokusu; derz yok.
		float soil = smoothstep(0.6, 0.85, fbm(root_pos * 0.5 + 23.0));
		float tufts = noise3(root_pos * 3.0 + 7.0);
		color = base * (0.82 + tufts * 0.3) * (0.92 + big * 0.16);
		color = mix(color, vec3(0.25, 0.21, 0.15) * (0.9 + grain * 0.2), soil * 0.55);
		height = (tufts * 0.03 + grain * 0.01 * detail);
		rough = 1.0;
		metal = 0.0;
		dirt_share = 0.0;
	} else if (surface == CAMO) {
		// Türk kara kuvvetleri deseni: kum sarısı taban üstünde iri, dalgalı kenarlı yeşil ve koyu gri lekeler.
		vec3 q = root_pos / camo_scale;
		float warp = noise3(q * 2.3 + 5.0) * 0.35;
		float green = noise3(q * vec3(0.75, 1.1, 0.75) + warp);
		float dark = noise3(q * vec3(0.8, 1.2, 0.8) + 37.0 + warp);
		float edge = max(fwidth(green), 0.002) * 1.5;
		float g = smoothstep(0.56 - edge, 0.56 + edge, green);
		float d = smoothstep(0.6 - edge, 0.6 + edge, dark) * (1.0 - g);
		color = mix(color, camo_green * (0.97 + big * 0.06), g);
		color = mix(color, camo_dark * (0.97 + big * 0.06), d);
		float blotch = smoothstep(0.5, 0.9, fbm(root_pos * 0.6 + 3.0));
		color *= 1.0 - blotch * 0.08;
		rough = clamp(rough + blotch * 0.1, 0.0, 1.0);
	} else {
		// Boyalı metal: hafif ton dalgası, sahada lekelenmiş boya.
		float blotch = smoothstep(0.5, 0.9, fbm(root_pos * 0.6 + 3.0));
		color *= 1.0 - blotch * 0.12;
		rough = clamp(rough + blotch * 0.1, 0.0, 1.0);
	}

	color *= COLOR.r;   // Blender modelinde pişirilmiş ortam kapanması (kod ağlarında 1)

	// Kir: zemine yakın sıçrama, duvarda yağmur izi, üst yüzde toz.
	float lift = root_pos.y;
	float splash = (1.0 - smoothstep(0.0, 0.9 + big * 1.2, lift)) * wall;
	float streak = smoothstep(0.55, 0.85, noise3(vec3(plane.x * 2.2, root_pos.y * 0.12, root_pos.z * 0.1 + seed)))
		* wall * (1.0 - an.y);
	float dust = up * smoothstep(0.4, 0.8, big);
	vec3 mud = surface == RUBBER ? vec3(0.13, 0.11, 0.09) : vec3(0.3, 0.26, 0.2);   // lastikte koyu çamur
	color = mix(color, mud, splash * 0.45 * dirt_share);
	color *= 1.0 - streak * 0.14 * dirt_share;
	color = mix(color, vec3(0.5, 0.46, 0.38), dust * 0.06 * dirt_share);
	rough = mix(rough, 0.95, max(splash, dust) * 0.5 * min(dirt_share, 1.0));
	metal *= 1.0 - splash * 0.6;

	// Yanık: wear büyüdükçe kurum lekeleri yayılır; kırık kenarın altı kararır.
	// Kurum her yeri karartır, lekelerde koyulaşır; yanık boya kahverengiye döner.
	float patches = fbm(root_pos * 0.45 + 11.0);
	float burnt = clamp(wear * (0.3 + patches * 1.7), 0.0, 1.0);
	if (damaged_base) {
		for (int i = 0; i < 4; i++) {
			vec4 site = damage_sites[i];
			if (site.w <= 0.0) { continue; }
			float d = distance(site_pos, site.xyz) / site.w + (patches - 0.5) * 0.36;
			if (surface == GLASS && d < 0.69 && grain > 0.28) { discard; }
			burnt = max(burnt, 1.0 - smoothstep(0.28, 1.0, d));
		}
	}
	color = mix(color, color * vec3(0.55, 0.42, 0.3), smoothstep(0.0, 0.25, wear) * 0.5);
	float edge_soot = 1.0 - smoothstep(0.0, 2.5, -above / unit);
	float soot = clamp(max(burnt, cut_active() ? edge_soot : 0.0), 0.0, 1.0);
	color = mix(color, vec3(0.045, 0.038, 0.032), soot * 0.92);
	rough = mix(rough, 0.95, soot);
	metal *= 1.0 - soot;

	vec3 n = NORMAL;
	if (!FRONT_FACING) {
		// Kırıktan görünen iç yüz.
		color = vec3(0.07, 0.065, 0.06);
		rough = 1.0;
		metal = 0.0;
		height = 0.0;
	}
	if (height != 0.0) {
		n = bump(n, VERTEX, height);
	}
	NORMAL = n;
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
	// Zemine değen kısımlarda ortam ışığı azalır.
	AO = mix(0.55, 1.0, smoothstep(0.0, 1.2, lift));
	AO_LIGHT_AFFECT = 0.0;
}
