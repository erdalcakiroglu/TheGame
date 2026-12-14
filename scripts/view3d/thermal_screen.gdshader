shader_type canvas_item;
// Termal sensör görüntüsü (KURALLAR §66, beyaz = sıcak): pencerenin görüntüsü gri tona çevrilir; sıcak cisimlerin
// işaret rengi (thermal_heat.gdshader, saf mor) beyaza döner. Arazi parlaklığı gün saatinden bağımsız okunur
// kalsın diye gain ile çarpılır ve terrain_max ile sınırlanır. Yalnızca görünümdür.

uniform float gain = 1.0;
uniform float lift = 0.08;
uniform float terrain_max = 0.6;
uniform float hot_min = 0.7;
uniform float flare_from = 0.85;   // bu parlaklığın üstü (alev, patlama, motor ışığı) sıcak sayılır
uniform float grain = 0.04;
uniform float scanline = 0.06;
uniform float frame = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float marker = min(c.r, c.b);
	float heat = smoothstep(0.1, 0.25, marker - c.g);
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float ground = clamp(lift + lum * gain, 0.0, terrain_max);
	ground = mix(ground, 1.0, smoothstep(flare_from, 1.0, max(c.r, c.g)) * step(c.b, c.r));   // sıcak renkli parlak ışık
	float value = mix(ground, mix(hot_min, 1.0, smoothstep(0.35, 0.95, marker)), heat);
	value += (hash(floor(UV / TEXTURE_PIXEL_SIZE) + frame) - 0.5) * grain;
	value *= 1.0 - scanline * step(0.5, fract(UV.y / TEXTURE_PIXEL_SIZE.y * 0.5));
	COLOR = vec4(vec3(clamp(value, 0.0, 1.0)), 1.0);
}
