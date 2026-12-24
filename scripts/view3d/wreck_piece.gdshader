shader_type spatial;
render_mode cull_disabled;
// Enkaz parçası (KURALLAR §182): modelin yalnız boyuna bir dilimi çizilir; kırık uçtan içi koyu görünür.

uniform float lo = -1000.0;
uniform float hi = 1000.0;
uniform vec3 tint : source_color = vec3(0.08, 0.075, 0.07);

varying float along;

void vertex() {
	along = VERTEX.z;
}

void fragment() {
	if (along < lo || along > hi) {
		discard;
	}
	ALBEDO = tint * (FRONT_FACING ? 1.0 : 0.4);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
