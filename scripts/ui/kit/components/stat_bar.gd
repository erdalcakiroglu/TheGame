extends VBoxContainer
## Değer çubuğu (UI/UX v2.0 §15.3, StatBar ve CapacityBar): başlık, "mevcut/azami" metni ve doluluk.
## Yalnızca verilen değeri gösterir, hesap yapmaz. Azami değer yoksa (≤ 0) "—" yazar, çubuk boş kalır.
## Kapasite modunda dolu çubuk uyarı rengi, aşım tehlike rengi alır (renk yanında metin de değişir).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

const MISSING := "—"

var capacity_mode := false
var fill_color := UiTokens.ACCENT
var current := 0.0
var maximum := 0.0
var _caption: Label
var _value: Label
var _bar: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	var head := HBoxContainer.new()
	add_child(head)
	_caption = Label.new()
	_caption.theme_type_variation = "KitCaption"
	_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_caption)
	_value = Label.new()
	_value.theme_type_variation = "KitBody"
	head.add_child(_value)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, UiTokens.px(8))
	_bar.draw.connect(_draw_bar)
	add_child(_bar)


func setup(caption: String, capacity := false) -> void:
	_caption.text = caption
	capacity_mode = capacity


## value_text boşsa "mevcut/azami" yazılır (ör. 70/110).
func set_values(new_current: float, new_maximum: float, value_text := "") -> void:
	current = new_current
	maximum = new_maximum
	if maximum <= 0.0:
		_value.text = MISSING
	elif value_text != "":
		_value.text = value_text
	else:
		_value.text = "%d/%d" % [roundi(current), roundi(maximum)]
	_value.add_theme_color_override("font_color", get_state_color() if capacity_mode else UiTokens.TEXT_PRIMARY)
	_bar.queue_redraw()


func get_ratio() -> float:
	return clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0


func get_value_text() -> String:
	return _value.text


func get_state_color() -> Color:
	if capacity_mode and maximum > 0.0:
		if current > maximum:
			return UiTokens.DANGER
		if current >= maximum:
			return UiTokens.WARNING
	return fill_color


func _draw_bar() -> void:
	var rect := Rect2(Vector2.ZERO, _bar.size)
	var radius := UiTokens.px(4)
	var back := StyleBoxFlat.new()
	back.bg_color = UiTokens.SURFACE_2.lightened(0.05)
	back.set_corner_radius_all(radius)
	_bar.draw_style_box(back, rect)
	var ratio := get_ratio()
	if ratio > 0.0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = get_state_color()
		fill.set_corner_radius_all(radius)
		_bar.draw_style_box(fill, Rect2(rect.position, Vector2(maxf(rect.size.x * ratio, radius * 2.0), rect.size.y)))
