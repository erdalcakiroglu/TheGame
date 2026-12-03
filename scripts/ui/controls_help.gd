extends PanelContainer
## Kısa kontrol yardımı; H tuşu veya "Kontroller" düğmesi ile açılıp kapanır.

const Texts := preload("res://scripts/core/texts.gd")


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var label := Label.new()
	label.text = Texts.t("help.text")
	add_child(label)
	visible = false


func toggle() -> void:
	visible = not visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"help_toggle"):
		toggle()
