shader_type spatial;

uniform vec3 center;
uniform vec2 half_size;
uniform bool rubber;
uniform bool leg;
uniform vec3 paint : source_color;
uniform float metallic;
uniform float roughness;
varying vec3 local;

void vertex() {
	local = (VERTEX - center) / half_size.xyy;
}

// Halkalar pikselden küçük olduğunda kenarları yumuşat.
float band(float d, float width, float px) {
	return 1.0 - smoothstep(width - px, width + px, abs(d));
}

void fragment() {
	float r = length(local.yz);
	float x = abs(local.x);
	float px = max(0.002, fwidth(r) * 0.5);
	float dx = max(0.002, fwidth(x) * 0.5);
	float fade = 1.0 - smoothstep(0.035, 0.18, max(px, dx));
	if (leg) {
		float dy = max(0.002, fwidth(local.y) * 0.5);
		float collar = band(local.y + 0.26, 0.055, dy) * (1.0 - smoothstep(0.04, 0.16, dy));
		float polished = band(local.y + 0.52, 0.20, dy);
		ALBEDO = mix(paint, vec3(0.48, 0.51, 0.55), 0.5 * polished) * (1.0 - 0.55 * collar);
		ROUGHNESS = mix(roughness, 0.23, polished);
	} else if (rubber) {
		float tread = smoothstep(0.88, 0.98, r);
		float grooves = (band(x, 0.035, dx) + band(x - 0.35, 0.032, dx)) * tread * fade;
		float side = (band(r - 0.74, 0.012, px) + band(r - 0.84, 0.009, px)) * x * fade;
		ALBEDO = mix(paint, vec3(0.019, 0.020, 0.023), 0.55 + 0.35 * tread) * (1.0 - 0.76 * grooves + 0.48 * side);
		ROUGHNESS = roughness - 0.12 * tread + 0.14 * grooves;
	} else {
		float face = smoothstep(0.9, 1.0, x) * fade;
		float recess = band(r - 0.61, 0.245, px) * face;
		float lip = band(r - 0.92, 0.035, px) * face;
		float seam = (band(r - 0.34, 0.018, px) + band(r - 0.86, 0.018, px)) * face;
		ALBEDO = paint * (1.0 - 0.40 * recess + 0.2 * lip - 0.46 * seam);
		ROUGHNESS = clamp(roughness + 0.14 * recess - 0.16 * lip, 0.1, 1.0);
	}
	METALLIC = leg ? max(metallic, 0.35) : metallic;
}
