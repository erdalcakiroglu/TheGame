extends HBoxContainer
## Yükseklik kademesi düğmeleri (Q / E ile aynı komut). Seçimi `selected` ile bildirir, durumu değiştirmez.

signal selected(level: int)

const Texts := preload("res://scripts/core/texts.gd")

var buttons: Array[Button] = []


## names: alçaktan yükseğe kademe adları.
func setup(names: Array, current: int) -> void:
	add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = Texts.t("panel.altitude")
	add_child(title)
	var group := ButtonGroup.new()
	for level in names.size():
		var button := Button.new()
		button.text = str(names[level])
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func(): selected.emit(level))
		add_child(button)
		buttons.append(button)
	show_level(current)


## Tuşla değişen kademeyi düğmelere yansıtır.
func show_level(level: int) -> void:
	for i in buttons.size():   # sessiz seçim grubun diğer düğmelerini kendiliğinden bırakmaz
		buttons[i].set_pressed_no_signal(i == level)
