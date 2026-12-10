// Kırık yapı (2.0 YER-1, KURALLAR §42): yıkılan parçanın üstü düzensiz bir çizgiyle silinir. Değerler
// örnek başınadır (instance uniform), böylece aynı kırık hem malzemede hem hedef vurgusunda uygulanır.
// cut_plane: xyz ağ uzayında kök yukarısı, w kırık yüksekliği (kök uzayı, model birimi; 1e6: sağlam).
// cut_shape: x düzensizlik genliği (model birimi), y model birimi başına desen sıklığı.

instance uniform vec4 cut_plane = vec4(0.0, 0.0, 0.0, 1000000.0);
instance uniform vec2 cut_shape = vec2(1.0, 0.4);

float cut_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float cut_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(cut_hash(i), cut_hash(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(cut_hash(i + vec3(0.0, 1.0, 0.0)), cut_hash(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(cut_hash(i + vec3(0.0, 0.0, 1.0)), cut_hash(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(cut_hash(i + vec3(0.0, 1.0, 1.0)), cut_hash(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

bool cut_active() {
	return cut_plane.w < 100000.0;
}

// > 0: kırığın üstünde (silinir); < 0: kırığa model birimi cinsinden uzaklık.
float cut_above(vec3 local) {
	if (!cut_active()) {
		return -1000000.0;
	}
	float scale = max(length(cut_plane.xyz), 1.0e-5);
	vec3 up = cut_plane.xyz / scale;
	vec3 across = (local - up * dot(local, up)) * cut_shape.y;   // kırık çizgisi yatayda dalgalanır
	// Büyük dalga, kırık dişler ve ince pürüz: kırık kenar testere gibi düzensiz olur.
	float ragged = (cut_noise(across * 0.9) - 0.5) * 1.6 * cut_shape.x + (cut_noise(across * 4.3 + 7.0) - 0.5) * 0.9 * cut_shape.x
		+ (cut_noise(local * cut_shape.y * 11.0) - 0.5) * 0.3 * cut_shape.x;
	return dot(local, cut_plane.xyz) - (cut_plane.w + ragged);
}
