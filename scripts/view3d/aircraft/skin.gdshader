shader_type spatial;
render_mode cull_back;
// Uçak boyası: panel çizgileri, panelden panele hafif ton farkı. UV metre cinsindendir.

uniform vec3 paint : source_color = vec3(0.62, 0.65, 0.68);
uniform vec2 panel_size = vec2(0.62, 0.46);
uniform float line_width = 0.007;
uniform float line_dark = 0.38;
uniform float roughness = 0.42;
uniform float metallic = 0.2;
uniform float specular = 0.5;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 cell = UV / panel_size;
	vec2 edge = (0.5 - abs(fract(cell) - 0.5)) * panel_size;
	vec2 soft = max(fwidth(UV), vec2(0.0005));
	vec2 line = 1.0 - smoothstep(vec2(line_width), vec2(line_width) + soft, edge);
	// Uzaktan çizgiler titreşmesin diye silinir.
	float strength = max(line.x, line.y) * clamp(line_width * 3.0 / max(soft.x, soft.y), 0.0, 1.0);
	float tone = 1.0 + (hash(floor(cell)) - 0.5) * 0.09;
	ALBEDO = paint * tone * (1.0 - strength * line_dark);
	ROUGHNESS = roughness + hash(floor(cell) + 7.0) * 0.12;
	METALLIC = metallic;
	SPECULAR = specular;
}
