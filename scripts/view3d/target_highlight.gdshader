shader_type spatial;
// Hedef vurgusu (KURALLAR §66): modelin üstüne eklenen ışık. Bakışa yan duran yüzler (duvarlar, kenarlar)
// biraz daha aydınlanır, bütün model gölgede kararmasın diye az bir ışık payı alır. Modelin biçimi değişmez.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

#include "res://scripts/view3d/ground_cut.gdshaderinc"   // kırık parçada vurgu da kırık çizgisini izler

varying vec3 local_pos;

uniform vec4 color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float rim_strength = 0.3;
uniform float rim_power = 2.5;
uniform float lift = 0.05;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	if (cut_above(local_pos) > 0.0) {
		discard;
	}
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	ALBEDO = color.rgb * (rim * rim_strength + lift);
}
