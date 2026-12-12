shader_type spatial;
// Hava savunması görüş örtüsü: overlay_clear ile aynı, ama savunmaların örtüleri üst üste binince koyulaşmaz.
// Örtüyü boyayan her piksel stencil'de işaretlenir; işaretli piksel bir daha boyanmaz (KURALLAR §66).
stencil_mode read, write, compare_not_equal, 7;
#include "res://scripts/view3d/overlay_clear.gdshaderinc"
