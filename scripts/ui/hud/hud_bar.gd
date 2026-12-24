extends VBoxContainer
## HUD durum çubuğu (HUD 2.0, KURALLAR §184): alan adı, sağda değer ve altında ince çubuk (gövde, enerji).
## Yalnızca verilen değeri gösterir, hesap yapmaz. Azami değer yoksa (≤ 0) "—" yazar, çubuk boş kalır.
## Durum rengi `fill_color` ile verilir; değer yazısı da aynı rengi alır (renk yanında yüzde de okunur).

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")

const MISSING := "—"
const BAR_HEIGHT := 5.0   # 1080p referans
const INLINE_CAPTION := 70.0
const INLINE_VALUE := 46.0

var fill_color := HudStyle.NORMAL:
	set(new_color):
		if fill_color != new_color:
			fill_color = new_color
			_refresh_colors()
var current := 0.0
var maximum := 0.0
var _caption: Label
var _value: Label
var _bar: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", HudStyle.px(3))
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	_caption = HudStyle.title("", HudStyle.SMALL_SIZE, HudStyle.SECONDARY)
	_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_caption)
	_value = HudStyle.label("", HudStyle.TEXT_SIZE, HudStyle.SECONDARY)
	head.add_child(_value)
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size = Vector2(0, HudStyle.px(BAR_HEIGHT))
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_refresh_colors()


## inline: tek satır (alan adı, çubuk, değer) ve küçük yazı; mini haritanın altındaki dar durum kutusu için.
func setup(caption: String, inline := false) -> void:
	_caption.text = caption
	if not inline:
		return
	var head: HBoxContainer = _caption.get_parent()
	head.add_theme_constant_override("separation", HudStyle.px(8))
	remove_child(_bar)
	head.add_child(_bar)
	head.move_child(_bar, 1)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.custom_minimum_size.y = HudStyle.px(4)
	_caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_caption.custom_minimum_size.x = HudStyle.px(INLINE_CAPTION)
	_value.custom_minimum_size.x = HudStyle.px(INLINE_VALUE)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for item: Label in [_caption, _value]:
		item.add_theme_font_size_override("font_size", HudStyle.px(HudStyle.SMALL_SIZE - 1))


func set_values(new_current: float, new_maximum: float, value_text := "") -> void:
	current = new_current
	maximum = new_maximum
	if maximum <= 0.0:
		_value.text = MISSING
	elif value_text != "":
		_value.text = value_text
	else:
		_value.text = "%d/%d" % [roundi(current), roundi(maximum)]
	_bar.queue_redraw()


func get_ratio() -> float:
	return clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0


func get_value_text() -> String:
	return _value.text


## Olağan durumda değer ikincil renkte kalır; uyarı ve kritik durumda çubukla aynı rengi alır.
func _refresh_colors() -> void:
	if _value == null:
		return
	_value.add_theme_color_override("font_color", HudStyle.SECONDARY if fill_color == HudStyle.NORMAL else fill_color)
	_bar.queue_redraw()


func _draw_bar() -> void:
	var radius := _bar.size.y * 0.5
	var track := StyleBoxFlat.new()
	track.bg_color = Color(HudStyle.TRACK, 0.85)
	track.set_corner_radius_all(int(ceil(radius)))
	_bar.draw_style_box(track, Rect2(Vector2.ZERO, _bar.size))
	var width := _bar.size.x * get_ratio()
	if width >= 1.0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = fill_color
		fill.set_corner_radius_all(int(ceil(radius)))
		_bar.draw_style_box(fill, Rect2(Vector2.ZERO, Vector2(width, _bar.size.y)))
