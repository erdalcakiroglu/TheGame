shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform sampler2D background : hint_screen_texture, repeat_disable, filter_linear;
#define HEAT_REFRACTION
#include "heat.gdshaderinc"
