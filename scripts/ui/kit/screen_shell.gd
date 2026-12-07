extends Control
## Ortak ekran kabuğu (UI/UX v2.0 §18, §26.1): üst durum şeridi, sol menü, içerik alanı ve alt eylem çubuğu.
## Komuta merkezi alt ekranları bu kabuğu paylaşır. Yalnızca yerleşimdir: menü seçimi `nav_selected`,
## geri düğmesi `back_requested` sinyaliyle bildirilir; hangi ekranın açılacağına ekran karar verir.
## Taban görüntü genişliği COMPACT_WIDTH altına inerse (ör. büyük arayüz ölçeği) sol menü ikonlu dar biçime geçer.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")

signal nav_selected(id: String)
signal back_requested

var top_bar: PanelContainer
var nav_rail: PanelContainer
var content: MarginContainer
var action_bar: PanelContainer
var action_left: HBoxContainer
var action_center: HBoxContainer
var action_right: HBoxContainer
var status_row: HBoxContainer
var top_actions: HBoxContainer
var compact := false

var _caption: Label
var _title: Label
var _back: Button
var _nav_list: VBoxContainer
var _nav_group := ButtonGroup.new()
var _nav_buttons := {}    # id -> Button
var _status_values := {}  # id -> Label


func _init() -> void:
	theme = UiThemeV2.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = UiTokens.BG_BASE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	_build_top_bar(column)
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 0)
	column.add_child(middle)
	nav_rail = PanelContainer.new()
	nav_rail.theme_type_variation = "KitNavRail"
	nav_rail.custom_minimum_size = Vector2(UiTokens.px(UiTokens.NAV_WIDTH), 0)
	middle.add_child(nav_rail)
	_nav_list = VBoxContainer.new()
	_nav_list.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	nav_rail.add_child(_nav_list)
	content = MarginContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		content.add_theme_constant_override("margin_" + side, UiTokens.px(UiTokens.SCREEN_EDGE))
	for side in ["top", "bottom"]:
		content.add_theme_constant_override("margin_" + side, UiTokens.px(UiTokens.SPACE_XL))
	middle.add_child(content)
	_build_action_bar(column)
	resized.connect(_update_compact)


func _build_top_bar(parent: Control) -> void:
	top_bar = PanelContainer.new()
	top_bar.theme_type_variation = "KitTopBar"
	top_bar.custom_minimum_size = Vector2(0, UiTokens.px(UiTokens.TOP_BAR))
	parent.add_child(top_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XL))
	top_bar.add_child(row)
	_back = ActionButton.make("", ActionButton.Kind.ICON, "back")
	_back.visible = false
	_back.activated.connect(func(): back_requested.emit())
	row.add_child(_back)
	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 0)
	row.add_child(titles)
	_caption = Label.new()
	_caption.theme_type_variation = "KitCaption"
	titles.add_child(_caption)
	_title = Label.new()
	_title.theme_type_variation = "KitPanelTitle"
	titles.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	status_row = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XXL))
	row.add_child(status_row)
	top_actions = HBoxContainer.new()
	top_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	top_actions.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	row.add_child(top_actions)


func _build_action_bar(parent: Control) -> void:
	action_bar = PanelContainer.new()
	action_bar.theme_type_variation = "KitActionBar"
	action_bar.custom_minimum_size = Vector2(0, UiTokens.px(UiTokens.ACTION_BAR))
	action_bar.visible = false
	parent.add_child(action_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	action_bar.add_child(row)
	action_left = HBoxContainer.new()
	action_left.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(action_left)
	action_center = HBoxContainer.new()
	action_center.alignment = BoxContainer.ALIGNMENT_CENTER
	action_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(action_center)
	action_right = HBoxContainer.new()
	action_right.alignment = BoxContainer.ALIGNMENT_CENTER
	action_right.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	row.add_child(action_right)


func set_title(caption: String, title: String) -> void:
	_caption.text = caption
	_title.text = title


## Üst şeritte geri düğmesi (ipucu metniyle).
func show_back(tooltip: String) -> void:
	_back.visible = true
	_back.tooltip_text = tooltip


func add_nav(id: String, label: String, icon_name: String) -> Button:
	var button := Button.new()
	button.theme_type_variation = "KitNav"
	button.toggle_mode = true
	button.button_group = _nav_group
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.icon = UiIcons.texture(icon_name, Color.WHITE)
	button.custom_minimum_size = Vector2(0, UiTokens.px(UiTokens.BUTTON_HEIGHT))
	button.set_meta("label", label)
	button.text = label
	button.tooltip_text = label
	button.pressed.connect(func(): nav_selected.emit(id))
	_nav_list.add_child(button)
	_nav_buttons[id] = button
	_update_compact()
	return button


func select_nav(id: String) -> void:
	if _nav_buttons.has(id):
		(_nav_buttons[id] as Button).set_pressed_no_signal(true)


func get_nav_button(id: String) -> Button:
	return _nav_buttons.get(id)


func set_nav_visible(value: bool) -> void:
	nav_rail.visible = value


## Üst şeritte başlıklı değer (ör. DAY 12). Aynı kimlikle tekrar çağrılırsa değeri günceller.
func set_status(id: String, caption: String, value: String, color: Color = UiTokens.TEXT_PRIMARY) -> Label:
	var label: Label = _status_values.get(id)
	if label == null:
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 0)
		status_row.add_child(box)
		var head := Label.new()
		head.theme_type_variation = "KitCaption"
		head.text = caption
		box.add_child(head)
		label = Label.new()
		label.theme_type_variation = "KitPanelTitle"
		box.add_child(label)
		_status_values[id] = label
	label.text = value
	label.add_theme_color_override("font_color", color)
	return label


func get_status(id: String) -> String:
	return (_status_values[id] as Label).text if _status_values.has(id) else ""


func set_action_bar_visible(value: bool) -> void:
	action_bar.visible = value


func _update_compact() -> void:
	var narrow := size.x > 0.0 and size.x < UiTokens.COMPACT_WIDTH
	if narrow == compact and not _nav_buttons.is_empty() and \
			(_nav_buttons.values()[0] as Button).text == ("" if narrow else str((_nav_buttons.values()[0] as Button).get_meta("label"))):
		return
	compact = narrow
	nav_rail.custom_minimum_size.x = UiTokens.px(UiTokens.NAV_COMPACT if compact else UiTokens.NAV_WIDTH)
	for button: Button in _nav_buttons.values():
		button.text = "" if compact else str(button.get_meta("label"))
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT
