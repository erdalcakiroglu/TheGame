shader_type spatial;
// Yarı saydam örtüler (tehlike alanı, sensör yelpazesi): ekranda görünen hedeflerin çevresinde saydamlaşır,
// böylece hedef örtünün arkasında buğulu görünmez (KURALLAR §66). Yalnızca görünümdür.
render_mode unshaded, cull_disabled, blend_mix, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform float aspect = 1.7778;          // ekran genişliği / yüksekliği
uniform float feather = 0.4;            // deliğin yumuşak kenarı (yarıçapın oranı)
uniform int hole_count = 0;
uniform vec4 holes[16];                 // xy: ekran konumu (0..1), z: yarıçap (ekran yüksekliğinin oranı)

void fragment() {
	vec4 c = use_vertex_color ? COLOR : color;
	float keep = 1.0;
	for (int i = 0; i < hole_count; i++) {
		vec2 d = (SCREEN_UV - holes[i].xy) * vec2(aspect, 1.0);
		float r = holes[i].z;
		keep = min(keep, smoothstep(r * (1.0 - feather), r, length(d)));
	}
	ALBEDO = c.rgb;
	ALPHA = c.a * keep;
}
