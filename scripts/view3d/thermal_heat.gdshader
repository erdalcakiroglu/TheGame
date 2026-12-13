shader_type spatial;
// Termal görüntüde sıcak cisim (KURALLAR §66): hedef modelinin üstüne ikinci bir geçiş olarak çizilir. Yalnızca termal
// katmanı (heat_bit) gören kamerada görünür; öbür kameralarda köşeler tek noktaya toplanır, hiçbir şey çizilmez.
// Çıktı işaret rengidir (saf mor); pencerenin ekran gölgelendiricisi (thermal_screen.gdshader) bunu beyaza çevirir.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://scripts/view3d/ground_cut.gdshaderinc"   // kırık parçada sıcak yüzey de kırık çizgisini izler

uniform uint heat_bit = 4u;   // görünürlük katmanı 3
instance uniform float heat = 1.0;   // 0: soğuk yüzey (beton zemin, moloz), çizilmez

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	if ((CAMERA_VISIBLE_LAYERS & heat_bit) == 0u || heat <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (cut_above(local_pos) > 0.0) {
		discard;
	}
	// Bakışa dönük yüzey daha parlak: beyaz leke yerine cismin biçimi okunur.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.0, 1.0) * mix(0.45, 1.0, facing) * heat;
}
