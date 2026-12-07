extends PanelContainer
## Özet göstergesi (UI/UX v2.0 §18): başlık, büyük değer, kısa açıklama; isteğe bağlı kapasite çubuğu.
## Tıklanınca/Enter ile `chosen` yayar (ilgili ekrana gitmek için). Değerleri çağıran verir; hesap yapmaz.

signal chosen

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")

var _icon: TextureRect
var _caption: Label
var _value: Label
var _sub: Label
var _bar: VBoxContainer
var _hovered := false


func _init() -> void:
	theme_type_variation = "KitCard"
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(head)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(_icon)
	_caption = Label.new()
	_caption.theme_type_variation = "KitCaption"
	head.add_child(_caption)
	_value = Label.new()
	_value.theme_type_variation = "KitKPI"
	column.add_child(_value)
	_sub = Label.new()
	_sub.theme_type_variation = "KitMuted"
	_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_sub)
	_bar = StatBar.new()
	_bar.visible = false
	column.add_child(_bar)
	for node in [head, _icon, _caption, _value, _sub, _bar]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func(): _hovered = true; _refresh())
	mouse_exited.connect(func(): _hovered = false; _refresh())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func setup(caption: String, icon_name: String, color: Color) -> void:
	_caption.text = caption
	_icon.texture = UiIcons.texture(icon_name, color, 18)
	_value.add_theme_color_override("font_color", color)


func set_value(value_text: String, sub_text: String) -> void:
	_value.text = value_text
	_sub.text = sub_text
	tooltip_text = "%s: %s · %s" % [_caption.text, value_text, sub_text]


## Kapasite çubuğu (dolu: uyarı, aşım: tehlike rengi).
func set_capacity(current: float, maximum: float) -> void:
	_bar.visible = true
	_bar.setup("", true)
	_bar.set_values(current, maximum, " ")


func get_value() -> String:
	return _value.text


func get_sub() -> String:
	return _sub.text


func get_bar() -> VBoxContainer:
	return _bar


func _gui_input(event: InputEvent) -> void:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed(&"ui_accept"):
		accept_event()
		chosen.emit()


func _refresh() -> void:
	theme_type_variation = "KitCardHover" if _hovered else "KitCard"


func _draw() -> void:
	if has_focus():
		draw_style_box(get_theme_stylebox("focus", "KitSecondary"), Rect2(Vector2.ZERO, size))
