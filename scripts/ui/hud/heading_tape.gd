extends Control
## Yön şeridi (HUD 2.0, KURALLAR §184): üst ortada yatay ölçek, sabit merkez işaretçisi ve üç haneli derece.
## 359° → 000° geçişi kesintisizdir (ölçek açı farkıyla çizilir). Ana ve ara yönler seçili dildeki kısaltmalarla
## (`compass.points`) ve işaretçi rengiyle yazılır. Yalnızca gösterir; değer `set_heading` ile verilir.

const Texts := preload("res://scripts/core/texts.gd")
const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")

const WIDTH := 500.0           # 1080p referans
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
	var center := size.x * 0.5
	var line_y := float(HudStyle.px(38))
	var per_degree := size.x / VISIBLE_DEGREES
	var small := HudStyle.px(HudStyle.SMALL_SIZE)
	var first := int(floor((heading - VISIBLE_DEGREES * 0.5) / 3.0)) * 3
	for degree in range(first, int(heading + VISIBLE_DEGREES * 0.5) + 4, 3):
		var x := center + (degree - heading) * per_degree
		if x < 0.0 or x > size.x:
			continue
		var fade := 1.0 - absf(x - center) / center
		var tint := Color(color, 0.4 + 0.55 * fade)
		var wrapped := posmod(degree, 360)
		var major := wrapped % 15 == 0
		var top := line_y - (HudStyle.px(11) if major else HudStyle.px(6))
		draw_line(Vector2(x + 1.0, line_y), Vector2(x + 1.0, top), Color(HudStyle.OUTLINE, 0.5 * tint.a), 1.0)
		draw_line(Vector2(x, line_y), Vector2(x, top), tint, 1.0)
		if major:
			var named := wrapped % 45 == 0
			var text: String = Texts.compass(wrapped) if named else "%03d" % wrapped
			var width := float(HudStyle.px(48))
			_text(Vector2(x - width * 0.5, line_y - HudStyle.px(18)), text, small,
				Color(HudStyle.REFERENCE if named else color, 0.5 + 0.5 * fade), width)
	draw_line(Vector2(0, line_y), Vector2(size.x, line_y), Color(color, 0.45), 1.0)
	# Sabit merkez işaretçisi (çizginin üstünde) ve altında sayısal yön
	var s := float(HudStyle.px(6))
	draw_colored_polygon(PackedVector2Array([Vector2(center, line_y - s * 1.6), Vector2(center - s, line_y + 1.0),
		Vector2(center + s, line_y + 1.0)]), HudStyle.REFERENCE)
	var box := float(HudStyle.px(100))
	_text(Vector2(center - box * 0.5, size.y - HudStyle.px(5)), get_text(), HudStyle.px(HudStyle.TEXT_SIZE + 5), HudStyle.REFERENCE, box)


func _text(at: Vector2, text: String, font_size: int, text_color: Color, width: float) -> void:
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, maxi(2, HudStyle.px(3)),
		Color(HudStyle.OUTLINE, HudStyle.OUTLINE.a * text_color.a))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, text_color)
