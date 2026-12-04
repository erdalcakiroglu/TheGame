extends PanelContainer
## Kısa kontrol yardımı; H tuşu veya "Kontroller" düğmesi ile açılıp kapanır.

const Texts := preload("res://scripts/core/texts.gd")


var _label: Label


func set_text_key(key: String) -> void:
	_label.text = Texts.t(key)


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	_label = Label.new()
	add_child(_label)
	set_text_key("help.text")
	visible = false


func toggle() -> void:
	visible = not visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"help_toggle"):
		toggle()
