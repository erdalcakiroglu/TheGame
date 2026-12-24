extends Control
## Hız ve irtifa şeridi (HUD 2.0, KURALLAR §184): sabit işaretçi, arkasında değerle kayan ölçek; büyük sayı ve birim.
## Ölçek ekranın iç tarafına bakar (solda sağ kenar, sağda sol kenar); büyük sayının üstüne ölçek yazısı gelmez.
## Yalnızca gösterir; değer `set_value` ile verilir (oyun değerini değiştirmez). Değer yoksa "—".
## mirrored: sağ kenardaki irtifa şeridi. compact: ölçeksiz kısa görünüm (Minimal mod).

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")

const HEIGHT := 240.0          # 1080p referans
const COMPACT_HEIGHT := 96.0
const WIDTH := 108.0
const SCALE_WIDTH := 24.0      # çentik sütunu
const MISSING := "—"

var caption := ""              # ekranda yazılmaz (birim yeter); erişilebilirlik ve testler için tutulur
var unit := ""
var step := 10.0               # küçük çentik aralığı (değer birimi)
var major_every := 4           # her kaçıncı çentik uzun ve yazılı
var span_steps := 20           # ölçekte görünen çentik sayısı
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
	var scale_w := 0.0 if compact else float(HudStyle.px(SCALE_WIDTH))
	var gap := float(HudStyle.px(10))
	var text_x := scale_w + gap if mirrored else 0.0
	var text_w := size.x - scale_w - gap
	var align := HORIZONTAL_ALIGNMENT_LEFT if mirrored else HORIZONTAL_ALIGNMENT_RIGHT
	if compact:   # ölçek yokken sayı ekran kenarına yaslanır
		align = HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
	var middle := size.y * 0.5
	var small := HudStyle.px(HudStyle.SMALL_SIZE)
	_text(Vector2(text_x, middle + HudStyle.px(14)), value_text, _value_size(text_w), color, text_w, align)
	_text(Vector2(text_x, middle + HudStyle.px(36)), unit, small, HudStyle.SECONDARY, text_w, align)
	if compact:
		return
	# Kayan ölçek: çentikler iç kenara yaslı, uzun çentiklerde değer yazısı. Büyük sayının çevresi boş kalır.
	var outer := 0.0 if mirrored else size.x
	var clear_top := middle - HudStyle.px(30)
	var clear_bottom := middle + HudStyle.px(46)
	var tick_gap := size.y / float(span_steps)
	var base := 0.0 if is_nan(value) else value
	var first := floori(base / step) - span_steps / 2 - 1
	var label_w := text_w - HudStyle.px(4)
	for i in span_steps + 3:
		var tick := first + i
		var y := middle - (tick * step - base) / step * tick_gap
		if y < 0.0 or y > size.y or (y > clear_top and y < clear_bottom):
			continue
		var fade := 1.0 - absf(y - middle) / (size.y * 0.5)
		var major := posmod(tick, major_every) == 0
		var length := scale_w * (1.0 if major else 0.45)
		var from_x := outer - length if not mirrored else outer
		var tint := Color(color, 0.45 + 0.5 * fade)
		draw_line(Vector2(from_x, y + 1.0), Vector2(from_x + length, y + 1.0), Color(HudStyle.OUTLINE, 0.5 * tint.a), 1.0)
		draw_line(Vector2(from_x, y), Vector2(from_x + length, y), tint, 1.0)
		if major and tick * step >= 0.0 and y > small and y < size.y - small * 0.3:
			_text(Vector2(text_x + HudStyle.px(4) if mirrored else 0.0, y + small * 0.36), str(int(round(tick * step))), small, tint,
				label_w, align)
	# Sabit işaretçi: çentik sütununda, ucu ekranın ortasına bakan üçgen.
	var s := float(HudStyle.px(6))
	var inward := -1.0 if mirrored else 1.0
	var tip := Vector2(HudStyle.px(5) if mirrored else size.x - HudStyle.px(5), middle)
	var base_x := tip.x - inward * s * 1.7
	draw_colored_polygon(PackedVector2Array([tip, Vector2(base_x, middle - s), Vector2(base_x, middle + s)]), HudStyle.REFERENCE)


func _text(at: Vector2, text: String, font_size: int, text_color: Color, width: float, align: int) -> void:
	draw_string_outline(_font, at, text, align, width, font_size, maxi(2, HudStyle.px(3)), Color(HudStyle.OUTLINE, HudStyle.OUTLINE.a * text_color.a))
	draw_string(_font, at, text, align, width, font_size, text_color)
