extends Control
## Ekranı karartan katman ve ortada başlıklı panel (ayarlar, kontroller). Geri düğmesi veya Esc kapatır.
## İçerik `body` kutusuna eklenir. Açıkken alttaki ekrana tıklanamaz.

signal closed

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")

var body: VBoxContainer
var back_button: Button
var _title: Label
var _panel: PanelContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(UiTokens.BG_BASE, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = "KitOverlay"
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	_panel.add_child(column)
	_title = Label.new()
	_title.theme_type_variation = "KitScreenTitle"
	column.add_child(_title)
	column.add_child(HSeparator.new())
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	column.add_child(body)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(footer)
	back_button = ActionButton.make("", ActionButton.Kind.SECONDARY, "back")
	back_button.activated.connect(close)
	footer.add_child(back_button)


## width: panel genişliği (1080 referans).
func setup(title: String, back_text: String, width := 760.0) -> void:
	_title.text = title
	back_button.text = back_text
	_panel.custom_minimum_size = Vector2(UiTokens.px(width), 0)


func open() -> void:
	visible = true
	back_button.grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
