extends Control
## Yön şeridi (UI/UX v2.0 §5.2): üst ortada yatay ölçek, sabit merkez işaretçisi ve üç haneli derece.
## 359° → 000° geçişi kesintisizdir (ölçek açı farkıyla çizilir). Ana ve ara yönler seçili dildeki kısaltmalarla (`compass.points`).
## Yalnızca gösterir; değer `set_heading` ile verilir.

const Texts := preload("res://scripts/core/texts.gd")
const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")

const WIDTH := 450.0           # 1080p referans (Standart HUD alanı ≤ %10, mini harita hariç)
const HEIGHT := 72.0
const VISIBLE_DEGREES := 90.0  # şeritte görünen açı

var heading := 0.0
var color := HudStyle.primary
var _font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_meta(&"hud_tape", true)   # HudStyle.recolor ana rengi yeniler
	custom_minimum_size = Vector2(HudStyle.px(WIDTH), HudStyle.px(HEIGHT))


func set_heading(degrees: float) -> void:
	heading = fposmod(degrees, 360.0)
	queue_redraw()


## Ekranda yazan değer ("090°").
func get_text() -> String:
	return "%03d°" % (int(round(heading)) % 360)


func _draw() -> void:
	if _font == null:
		_font = get_theme_default_font()
	draw_style_box(HudStyle.panel_box(HudStyle.TAPE_ALPHA, false), Rect2(Vector2.ZERO, size).grow_individual(
		HudStyle.px(24), 0, HudStyle.px(24), 0))
	var center := size.x * 0.5
	var scale_y := float(HudStyle.px(30))
	var per_degree := size.x / VISIBLE_DEGREES
	var small := HudStyle.px(HudStyle.SMALL_SIZE)
	var first := int(floor((heading - VISIBLE_DEGREES * 0.5) / 5.0)) * 5
	for degree in range(first, int(heading + VISIBLE_DEGREES * 0.5) + 6, 5):
		var x := center + (degree - heading) * per_degree
		if x < 0.0 or x > size.x:
			continue
		var fade := 1.0 - absf(x - center) / center
		var tick_color := Color(color, 0.2 + 0.6 * fade)
		var wrapped := posmod(degree, 360)
		var major := wrapped % 15 == 0
		draw_line(Vector2(x, scale_y), Vector2(x, scale_y - (HudStyle.px(10) if major else HudStyle.px(5))), tick_color, 1.0, true)
		if major:
			var named := wrapped % 45 == 0
			var text: String = Texts.compass(wrapped) if named else "%03d" % wrapped
			var width := float(HudStyle.px(48))
			_text(Vector2(x - width * 0.5, scale_y - HudStyle.px(14)), text, small, Color(color if named else HudStyle.SECONDARY, 0.35 + 0.65 * fade), width)
	draw_line(Vector2(0, scale_y), Vector2(size.x, scale_y), Color(color, 0.18), 1.0)
	# Merkez işaretçisi ve değer
	var s := float(HudStyle.px(6))
	draw_colored_polygon(PackedVector2Array([Vector2(center, scale_y + 1), Vector2(center - s, scale_y + s * 1.5),
		Vector2(center + s, scale_y + s * 1.5)]), color)
	var box := float(HudStyle.px(80))
	_text(Vector2(center - box * 0.5, size.y - HudStyle.px(4)), get_text(), HudStyle.px(HudStyle.TEXT_SIZE + 3), color, box)


func _text(at: Vector2, text: String, font_size: int, text_color: Color, width: float) -> void:
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, maxi(2, HudStyle.px(5)), HudStyle.OUTLINE)
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, text_color)
