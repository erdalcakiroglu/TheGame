shader_type spatial;
varying vec3 pos;
varying vec3 weights;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	weights = pow(abs(normalize(MODEL_NORMAL_MATRIX * NORMAL)), vec3(4.0));
	weights /= dot(weights, vec3(1.0));
}

void fragment() {
	// Aynı kümedeki parçalar boyunca devam eden ince tortu çizgileri.
	float layer = dot(pos, vec3(0.11, 0.84, -0.17)) + 0.09 * sin(pos.x * 1.7 + pos.z);
	float fade = 1.0 - smoothstep(0.06, 0.5, fwidth(layer));
	float seam = 1.0 - smoothstep(0.015, 0.13, abs(fract(layer) - 0.5));
	float band = 0.90 + 0.10 * sin(layer * 2.4) - seam * fade * 0.32;
	vec3 uv = pos * 0.07;
	vec3 rock = texture(stone, uv.yz).rgb * weights.x
		+ texture(stone, uv.xz).rgb * weights.y + texture(stone, uv.xy).rgb * weights.z;
	ALBEDO = (rock + vec3(0.025)) * COLOR.rgb * 3.1 * band;
	ROUGHNESS = 0.98;
}
