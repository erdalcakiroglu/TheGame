extends PanelContainer
## Görev içi hangar penceresi (KURALLAR §51): uçak ve mühimmat seçilir. Oyun durumunu değiştirmez;
## seçimi `confirmed` sinyaliyle bildirir.

const Texts := preload("res://scripts/core/texts.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

signal confirmed(uid: String, loadout: Dictionary)
signal abandon_pressed

var forced := false   # düşen uçağın yerine yedek seçiliyor: vazgeçilemez, görev bırakılabilir
var selected_uid := ""
var apply_button: Button
var aircraft_buttons := {}   # uid -> Button

var _roster: RefCounted
var _catalog: RefCounted
var _aircraft: Node2D
var _stock_info := Callable()   # () -> {limited, stock}: hangarda yüklenebilecek mühimmat (MissionScene.get_stock_info)
var _loadout := {}
var _munition_box: VBoxContainer
var _info_label: Label


func setup(roster: RefCounted, catalog: RefCounted, aircraft: Node2D, stock_info: Callable) -> void:
	_roster = roster
	_catalog = catalog
	_aircraft = aircraft
	_stock_info = stock_info
	theme = UiThemeV2.get_theme()   # yeni arayüz görünümü (Esc menüsüyle aynı)
	theme_type_variation = "KitCard"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	visible = false


func open(replacement: bool) -> void:
	forced = replacement
	var choices: Array = _roster.spares() if forced else []
	selected_uid = str(choices[0]["uid"]) if not choices.is_empty() else _roster.current_uid
	_loadout = _default_loadout(selected_uid)
	_rebuild()
	visible = true


func close() -> void:
	visible = false


func get_loadout() -> Dictionary:
	return _loadout.duplicate()


func select_aircraft(uid: String) -> void:
	if _roster.block_reason(uid) != "" or (forced and uid == _roster.current_uid):
		return
	selected_uid = uid
	_loadout = _default_loadout(uid)
	_rebuild()


func change_count(munition_id: String, delta: int) -> void:
	if delta > 0 and not _can_add(munition_id):
		return
	_loadout[munition_id] = maxi(0, int(_loadout.get(munition_id, 0)) + delta)
	_rebuild()


func fill(munition_id: String) -> void:
	while _can_add(munition_id):
		_loadout[munition_id] = int(_loadout.get(munition_id, 0)) + 1
	_rebuild()


func _data(uid: String) -> Dictionary:
	return _catalog.get_aircraft(str(_roster.get_entry(uid)["type_id"]))


## Şimdiki yüklemenin bu uçağa sığan kısmı.
func _default_loadout(uid: String) -> Dictionary:
	var result := {}
	var data := _data(uid)
	var info: Dictionary = _stock_info.call()
	for munition_id in _aircraft.get_planned_loadout():
		if not (data["equipment_ids"] as Array).has(munition_id):
			continue
		for i in int(_aircraft.get_planned_loadout()[munition_id]):
			if not LoadoutRules.can_add(result, munition_id, _catalog, int(data["game_stats"]["equipment_slots"])) \
					or (info["limited"] and not LoadoutRules.can_add_from_stock(result, munition_id, info["stock"])):
				break
			result[munition_id] = int(result.get(munition_id, 0)) + 1
	return result


func _can_add(munition_id: String) -> bool:
	var data := _data(selected_uid)
	if not (data["equipment_ids"] as Array).has(munition_id):
		return false
	if not LoadoutRules.can_add(_loadout, munition_id, _catalog, int(data["game_stats"]["equipment_slots"])):
		return false
	var info: Dictionary = _stock_info.call()
	return not info["limited"] or LoadoutRules.can_add_from_stock(_loadout, munition_id, info["stock"])


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	aircraft_buttons.clear()
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(UiTokens.px(520), 0)
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	add_child(column)
	var title := Label.new()
	title.text = Texts.t("hangar.replacement_title" if forced else "hangar.title")
	title.theme_type_variation = &"KitPanelTitle"
	column.add_child(title)
	var group := ButtonGroup.new()
	for entry in _roster.entries:
		var uid: String = entry["uid"]
		var data := _data(uid)
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = &"KitSecondary"
		var hp: int = _aircraft.hp if uid == _roster.current_uid else int(entry["hp"])
		var text := Texts.t("hangar.row", [entry["name"], data["display_name"], hp, int(data["game_stats"]["hp"])])
		var reason: String = _roster.block_reason(uid)
		if reason == "" and forced and uid == _roster.current_uid:
			reason = "lost"
		if reason != "":
			text += " — " + Texts.t("hangar.blocked_" + reason)
			button.disabled = true
		elif uid == _roster.current_uid:
			text += " — " + Texts.t("hangar.current")
		button.text = text
		button.set_pressed_no_signal(uid == selected_uid)
		button.pressed.connect(select_aircraft.bind(uid))
		column.add_child(button)
		aircraft_buttons[uid] = button
	_munition_box = VBoxContainer.new()
	column.add_child(_munition_box)
	for munition_id in _data(selected_uid)["equipment_ids"]:
		_add_munition_row(str(munition_id))
	_info_label = Label.new()
	_info_label.theme_type_variation = &"KitMuted"
	var slots := int(_data(selected_uid)["game_stats"]["equipment_slots"])
	_info_label.text = Texts.t("prep.capacity", [LoadoutRules.total_cost(_loadout, _catalog), slots])
	column.add_child(_info_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(row)
	apply_button = Button.new()
	apply_button.focus_mode = Control.FOCUS_NONE
	apply_button.theme_type_variation = &"KitPrimary"
	apply_button.text = Texts.t("hangar.apply", [ceili(_aircraft.get_service_seconds())])
	apply_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	apply_button.pressed.connect(func(): confirmed.emit(selected_uid, get_loadout()))
	row.add_child(apply_button)
	var other := Button.new()
	other.focus_mode = Control.FOCUS_NONE
	other.theme_type_variation = &"KitSecondary"
	other.text = Texts.t("hud.abandon" if forced else "hangar.cancel")
	other.pressed.connect(func():
		if forced:
			abandon_pressed.emit()
		else:
			close())
	row.add_child(other)
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


func _add_munition_row(munition_id: String) -> void:
	var munition: Dictionary = _catalog.get_munition(munition_id)
	var row := HBoxContainer.new()
	_munition_box.add_child(row)
	var label := Label.new()
	var info: Dictionary = _stock_info.call()
	if info["limited"]:   # depoda kalan = alınabilecek − bu yüklemeye alınan
		label.text = Texts.t("hangar.munition", [munition["display_name"], int(munition["game_stats"]["capacity_cost"]),
			int(info["stock"].get(munition_id, 0)) - int(_loadout.get(munition_id, 0))])
	else:
		label.text = Texts.t("hangar.munition_unlimited", [munition["display_name"], int(munition["game_stats"]["capacity_cost"])])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	for item in [["−", change_count.bind(munition_id, -1), int(_loadout.get(munition_id, 0)) == 0],
			["count", Callable(), false],
			["+", change_count.bind(munition_id, 1), not _can_add(munition_id)],
			[Texts.t("prep.fill"), fill.bind(munition_id), not _can_add(munition_id)]]:
		if item[0] == "count":
			var count := Label.new()
			count.text = str(int(_loadout.get(munition_id, 0)))
			count.custom_minimum_size = Vector2(24, 0)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(count)
			continue
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = item[0]
		button.disabled = item[2]
		button.pressed.connect(item[1])
		row.add_child(button)
