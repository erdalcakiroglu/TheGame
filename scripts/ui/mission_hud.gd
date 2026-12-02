extends CanvasLayer
## Görev ekranı arayüzü: alt panelde araç kartı ve mühimmat düğmeleri, üstte olay mesajı.
## Oyun durumunu doğrudan değiştirmez: mühimmat seçimi için aracın komut metodunu çağırır,
## olayları sinyallerden dinler.

const Texts := preload("res://scripts/core/texts.gd")

var _aircraft: Node2D
var _catalog: RefCounted
var _message_seconds := 0.0
var _card_label: Label
var _message_label: Label
var _button_row: HBoxContainer
var _buttons := {}   # mühimmat_id -> Button
var _group := ButtonGroup.new()
var _message_token := 0


func setup(aircraft: Node2D, combat: RefCounted, catalog: RefCounted, ui_settings: Dictionary, defense_system: RefCounted) -> void:
	_aircraft = aircraft
	_catalog = catalog
	_message_seconds = float(ui_settings["message_seconds"])
	layer = 10
	_build_message_label()
	_build_bottom_panel()
	combat.attack_resolved.connect(_on_attack_resolved)
	defense_system.defense_fired.connect(_on_defense_fired)
	aircraft.hp_changed.connect(func(_hp, _max): _refresh_card())
	aircraft.move_rejected.connect(func(_t): _show_message(Texts.t("move.rejected")))
	aircraft.state_changed.connect(func(_s): _refresh_card())
	aircraft.selected_changed.connect(func(_s): _refresh_card())
	aircraft.ammo_changed.connect(_refresh_buttons)
	aircraft.munition_selected.connect(_on_munition_selected)
	_refresh_card()
	_refresh_buttons()


func _build_message_label() -> void:
	_message_label = Label.new()
	_message_label.position = Vector2(16, 12)
	_message_label.add_theme_font_size_override("font_size", 20)
	_message_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_message_label.add_theme_constant_override("outline_size", 6)
	add_child(_message_label)


func _build_bottom_panel() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 0.0
	panel.offset_right = 0.0
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	_card_label = Label.new()
	_card_label.custom_minimum_size = Vector2(320, 0)
	row.add_child(_card_label)
	_button_row = HBoxContainer.new()
	_button_row.add_theme_constant_override("separation", 8)
	row.add_child(_button_row)
	for munition_id in _aircraft.get_ammo_ids():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _group
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_button_pressed.bind(munition_id))
		_button_row.add_child(button)
		_buttons[munition_id] = button


func _on_button_pressed(munition_id: String) -> void:
	_aircraft.select_munition(munition_id)


func _on_munition_selected(munition_id: String) -> void:
	if munition_id == "":
		for button in _buttons.values():
			button.set_pressed_no_signal(false)
	elif _buttons.has(munition_id):
		_buttons[munition_id].set_pressed_no_signal(true)


func _refresh_card() -> void:
	var state_key := "state.ready"
	if _aircraft.state == _aircraft.State.MOVING:
		state_key = "state.moving"
	elif _aircraft.state == _aircraft.State.DISABLED:
		state_key = "state.disabled"
	_card_label.text = Texts.t("hud.card", [_aircraft.display_name, Texts.t(state_key), _aircraft.hp, _aircraft.max_hp])


func _on_defense_fired(result: Dictionary) -> void:
	var text: String
	if result["hit"]:
		text = Texts.t("defense.hit", [result["damage"], result["aircraft_hp"], result["aircraft_max_hp"]])
		if result["aircraft_disabled"]:
			text += "  " + Texts.t("aircraft.disabled")
	else:
		text = Texts.t("defense.miss", [int(result["hit_chance"])])
	_show_message(text)


func _refresh_buttons() -> void:
	for munition_id in _buttons:
		var button: Button = _buttons[munition_id]
		var ammo: int = _aircraft.get_ammo(munition_id)
		button.text = Texts.t("hud.munition", [_catalog.get_munition(munition_id)["display_name"], ammo])
		button.disabled = ammo <= 0


func _on_attack_resolved(result: Dictionary) -> void:
	if result["ok"] and not result["hit"]:
		_show_message(Texts.t("attack.miss", [result["target_name"], int(result["hit_chance"])]))
	elif result["ok"]:
		var text := Texts.t("attack.hit", [result["target_name"], result["damage"], result["target_hp"], result["target_max_hp"]])
		if result["target_disabled"]:
			text += "  " + Texts.t("attack.target_destroyed", [result["target_name"]])
		_show_message(text)
	elif result["reason"] == "out_of_range":
		_show_message(Texts.t("attack.out_of_range", [result["distance"], result["range"]]))
	else:
		_show_message(Texts.t("attack." + str(result["reason"])))


func _show_message(text: String) -> void:
	_message_label.text = text
	_message_token += 1
	var token := _message_token
	await get_tree().create_timer(_message_seconds).timeout
	if token == _message_token:
		_message_label.text = ""


func show_message(text: String) -> void:
	_show_message(text)
