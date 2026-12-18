extends HBoxContainer
## Görüntü kalitesi seçimi (ana menü ve görev ekranı). Seçimi kaydeder ve `selected` ile bildirir.

signal selected(id: String)

const Texts := preload("res://scripts/core/texts.gd")
const Quality := preload("res://scripts/view3d/quality.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

var buttons := {}   # kademe kimliği -> düğme


func _init() -> void:
	add_theme_constant_override("separation", 6)
	var settings: Dictionary = ViewSettings.read().get("quality", {})
	if settings.is_empty():
		return
	var title := Label.new()
	title.text = Texts.t("quality.title")
	add_child(title)
	var group := ButtonGroup.new()
	var current := Quality.selected_id(settings)
	for level in settings["levels"] + [{"id": Quality.AUTO}]:
		var id := str(level["id"])
		var button := Button.new()
		button.text = Texts.t("quality." + id)
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_pressed_no_signal(id == current)
		button.pressed.connect(func():
			OptionsService.save_quality(id)
			selected.emit(id))
		add_child(button)
		buttons[id] = button
