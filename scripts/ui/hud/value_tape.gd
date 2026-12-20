extends Control
## Hız ve irtifa şeridi (UI/UX v2.0 §5.1): başlık, büyük sayı ve birim; yanında değerle kayan ince ölçek.
## Yalnızca gösterir; değer `set_value` ile verilir (oyun değerini değiştirmez). Değer yoksa "—".
## mirrored: ölçek sayının solunda (sağ kenardaki irtifa şeridi için). compact: ölçeksiz kısa görünüm (Minimal mod).

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")

const HEIGHT := 220.0          # 1080p referans
const COMPACT_HEIGHT := 96.0
const WIDTH := 140.0
const SCALE_WIDTH := 26.0
const MISSING := "—"

var caption := ""
var unit := ""
var step := 10.0               # küçük çentik aralığı (değer birimi)
var major_every := 5           # her kaçıncı çentik yazılı
var span_steps := 14           # ölçekte görünen çentik sayısı
var mirrored := false
var value: float = NAN
var value_text := MISSING
var color := HudStyle.primary
var compact := false

var _font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_meta(&"hud_tape", true)   # HudStyle.recolor ana rengi yeniler
	custom_minimum_size = Vector2(HudStyle.px(WIDTH), HudStyle.px(HEIGHT))


func set_compact(on: bool) -> void:
	compact = on
	custom_minimum_size.y = HudStyle.px(COMPACT_HEIGHT if on else HEIGHT)
	queue_redraw()


func setup(caption_text: String, unit_text: String, tick_step: float, major: int) -> void:
	caption = caption_text
	unit = unit_text
	step = tick_step
	major_every = major
	queue_redraw()


## shown: ekranda yazan metin (ör. binlik ayraçlı); boşsa değerden üretilir.
func set_value(new_value: float, shown := "") -> void:
	value = new_value
	value_text = MISSING if is_nan(new_value) else (shown if shown != "" else str(int(round(new_value))))
	queue_redraw()


## Büyük sayının yazı boyu: şeride sığmayan uzun sayı (ör. "18.300") kesilmesin diye küçülür.
func _value_size(width: float) -> int:
	var full := HudStyle.px(HudStyle.VALUE_SIZE)
	var wide := get_theme_default_font().get_string_size(value_text, HORIZONTAL_ALIGNMENT_LEFT, -1, full).x
	return full if wide <= width else maxi(1, floori(full * width / wide))


func _draw() -> void:
	if _font == null:
		_font = get_theme_default_font()
	draw_style_box(HudStyle.panel_box(HudStyle.TAPE_ALPHA, false), Rect2(Vector2.ZERO, size).grow_individual(
		HudStyle.px(6), 0, HudStyle.px(6), 0))
	var scale_w := 0.0 if compact else float(HudStyle.px(SCALE_WIDTH))
	var scale_x := 0.0 if mirrored else size.x - scale_w
	var text_x := scale_w + HudStyle.px(10) if mirrored else 0.0
	var text_w := size.x - scale_w - HudStyle.px(10)
	var align := HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
	# Başlık, değer ve birim (dikey ortada)
	var middle := size.y * 0.5
	_text(Vector2(text_x, middle - HudStyle.px(28)), caption, HudStyle.px(HudStyle.SMALL_SIZE), HudStyle.SECONDARY, text_w, align)
	_text(Vector2(text_x, middle + HudStyle.px(14)), value_text, _value_size(text_w), color, text_w, align)
	_text(Vector2(text_x, middle + HudStyle.px(36)), unit, HudStyle.px(HudStyle.SMALL_SIZE), HudStyle.SECONDARY, text_w, align)
	if compact:
		return
	# Kayan ölçek: ortadaki işaret güncel değerdir.
	var gap := size.y / float(span_steps)
	var base := 0.0 if is_nan(value) else value
	var first := floori(base / step) - span_steps / 2 - 1
	for i in span_steps + 3:
		var tick := first + i
		var y := middle - (tick * step - base) / step * gap
		if y < 0.0 or y > size.y:
			continue
		var fade := 1.0 - absf(y - middle) / (size.y * 0.5)
		var major := tick % major_every == 0
		var length := scale_w * (0.75 if major else 0.4)
		var from_x := scale_x + (0.0 if mirrored else scale_w - length)
		draw_line(Vector2(from_x, y), Vector2(from_x + length, y), Color(color, 0.25 + 0.5 * fade), 1.0, true)
	var edge := scale_x + (scale_w if mirrored else 0.0)
	draw_line(Vector2(edge, 0), Vector2(edge, size.y), Color(color, 0.18), 1.0)
	# Merkez işaretçisi (üçgen)
	var tip := Vector2(scale_x + (0.0 if mirrored else scale_w), middle)
	var back := -1.0 if not mirrored else 1.0
	var s := float(HudStyle.px(7))
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(back * s * 1.4, -s), tip + Vector2(back * s * 1.4, s)]), color)


func _text(at: Vector2, text: String, font_size: int, text_color: Color, width: float, align: int) -> void:
	draw_string_outline(_font, at, text, align, width, font_size, maxi(2, HudStyle.px(5)), HudStyle.OUTLINE)
	draw_string(_font, at, text, align, width, font_size, text_color)
