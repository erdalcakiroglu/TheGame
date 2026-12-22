extends PanelContainer
## Görev içi hangar penceresi (KURALLAR §51): uçak ve mühimmat seçilir. Oyun durumunu değiştirmez;
## seçimi `confirmed` sinyaliyle bildirir.

const Texts := preload("res://scripts/core/texts.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")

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
var _list_scroll: ScrollContainer
var capacity_bar: VBoxContainer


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
	_list_scroll = null   # yeni açılışta liste baştan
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


func clear_loadout() -> void:
	_loadout.clear()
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
	var scrolled := _list_scroll.scroll_vertical if is_instance_valid(_list_scroll) else 0
	for child in get_children():
		remove_child(child)
		child.queue_free()
	aircraft_buttons.clear()
	var column: VBoxContainer = _box(VBoxContainer.new(), UiTokens.SPACE_M)
	add_child(column)
	var head: VBoxContainer = _box(VBoxContainer.new(), 0)
	column.add_child(head)
	head.add_child(_label("hangar.replacement_title" if forced else "hangar.title", &"KitPanelTitle"))
	head.add_child(_label("hangar.replacement_hint" if forced else "hangar.hint", &"KitMuted"))
	var body: HBoxContainer = _box(HBoxContainer.new(), UiTokens.SPACE_L)
	column.add_child(body)
	# Yükseklik ekrana sığar: uzun uçak listesi kendi içinde kayar.
	var room := get_viewport_rect().size.y / maxf(get_global_transform().get_scale().y, 0.01)
	var height := _list_height(room)
	body.add_child(_aircraft_column(height))
	body.add_child(VSeparator.new())
	body.add_child(_loadout_column())
	var row: HBoxContainer = _box(HBoxContainer.new(), UiTokens.SPACE_S)
	column.add_child(row)
	var other := _button("hud.abandon" if forced else "hangar.cancel", &"KitSecondary")
	other.pressed.connect(func():
		if forced:
			abandon_pressed.emit()
		else:
			close())
	row.add_child(other)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	apply_button = _button("", &"KitPrimary")
	apply_button.text = Texts.t("hangar.apply", [ceili(_aircraft.get_service_seconds())])
	apply_button.custom_minimum_size = Vector2(UiTokens.px(260), 0)
	apply_button.pressed.connect(func(): confirmed.emit(selected_uid, get_loadout()))
	row.add_child(apply_button)
	_list_scroll.set_deferred("scroll_vertical", scrolled)
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


func _list_height(room: float) -> float:
	return clampf(room - UiTokens.px(230), UiTokens.px(220), UiTokens.px(430))


## Sol sütun: uçaklar. Seçilebilenler önce, tamirde veya düşmüş olanlar sonda.
func _aircraft_column(height: float) -> VBoxContainer:
	var column: VBoxContainer = _box(VBoxContainer.new(), UiTokens.SPACE_S)
	var ready: Array = []
	var blocked: Array = []
	for entry in _roster.entries:
		(ready if _block_reason(str(entry["uid"])) == "" else blocked).append(entry)
	var caption := _label("", &"KitCaption")
	caption.text = Texts.t("hangar.aircraft_list", [ready.size()])
	column.add_child(caption)
	_list_scroll = ScrollContainer.new()
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.custom_minimum_size = Vector2(UiTokens.px(330), height)
	column.add_child(_list_scroll)
	var list: VBoxContainer = _box(VBoxContainer.new(), UiTokens.SPACE_XS)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(list)
	var group := ButtonGroup.new()
	for entry in ready + blocked:
		var uid: String = entry["uid"]
		var data := _data(uid)
		var button := _button("", &"KitSecondary")
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var text := Texts.t("hangar.row", [entry["name"], data["display_name"], _hp(uid), int(data["game_stats"]["hp"])])
		var reason := _block_reason(uid)
		if reason != "":
			text += " · " + Texts.t("hangar.blocked_" + reason)
			button.disabled = true
		elif uid == _roster.current_uid:
			text += " · " + Texts.t("hangar.current")
		button.text = text
		button.set_pressed_no_signal(uid == selected_uid)
		button.pressed.connect(select_aircraft.bind(uid))
		list.add_child(button)
		aircraft_buttons[uid] = button
	return column


## Sağ sütun: seçili uçağın gövdesi, mühimmatı ve kapasitesi.
func _loadout_column() -> VBoxContainer:
	var column: VBoxContainer = _box(VBoxContainer.new(), UiTokens.SPACE_S)
	column.custom_minimum_size = Vector2(UiTokens.px(430), 0)
	var data := _data(selected_uid)
	var name_label := _label("", &"KitAccent")
	name_label.text = "%s · %s" % [_roster.get_entry(selected_uid)["name"], data["display_name"]]
	column.add_child(name_label)
	var hull := StatBar.new()
	hull.setup(Texts.t("hangar.hull"))
	column.add_child(hull)
	hull.set_values(_hp(selected_uid), float(data["game_stats"]["hp"]))
	column.add_child(HSeparator.new())
	var head: HBoxContainer = _box(HBoxContainer.new(), UiTokens.SPACE_S)
	column.add_child(head)
	var caption := _label("hangar.munitions", &"KitCaption")
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(caption)
	var empty := LoadoutRules.total_cost(_loadout, _catalog) == 0
	var clear_button := _button("hangar.clear", &"KitSecondary")
	clear_button.disabled = empty
	clear_button.pressed.connect(clear_loadout)
	head.add_child(clear_button)
	_munition_box = _box(VBoxContainer.new(), UiTokens.SPACE_XS)
	column.add_child(_munition_box)
	for munition_id in data["equipment_ids"]:
		_add_munition_row(str(munition_id))
	var armed: bool = not (data["equipment_ids"] as Array).is_empty()
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	capacity_bar = StatBar.new()
	capacity_bar.setup(Texts.t("hangar.capacity"), true)
	column.add_child(capacity_bar)
	capacity_bar.set_values(LoadoutRules.total_cost(_loadout, _catalog), float(data["game_stats"]["equipment_slots"]))
	_info_label = _label("", &"KitMuted")
	_info_label.text = Texts.t("hangar.unarmed" if not armed else "hangar.no_munition") if empty else " "
	var location := UiFormat.somj_location(data, _loadout)
	if location != "":
		_info_label.text = location
	if empty and armed:
		_info_label.add_theme_color_override("font_color", UiTokens.WARNING)
	column.add_child(_info_label)
	return column


func _add_munition_row(munition_id: String) -> void:
	var munition: Dictionary = _catalog.get_munition(munition_id)
	var row: HBoxContainer = _box(HBoxContainer.new(), UiTokens.SPACE_XS)
	_munition_box.add_child(row)
	var names: VBoxContainer = _box(VBoxContainer.new(), 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	var title := _label("", &"KitBody")
	title.text = str(munition["display_name"])
	names.add_child(title)
	var cost := int(munition["game_stats"]["capacity_cost"])
	var info: Dictionary = _stock_info.call()
	var detail := _label("", &"KitMuted")
	if info["limited"]:   # depoda kalan = alınabilecek − bu yüklemeye alınan
		detail.text = Texts.t("hangar.munition", [cost, int(info["stock"].get(munition_id, 0)) - int(_loadout.get(munition_id, 0))])
	else:
		detail.text = Texts.t("hangar.munition_unlimited", [cost])
	# Seçimi belirleyen değerler burada da yazar (brifingdeki gibi): hasar ve güdüm.
	detail.text += Texts.t("hangar.munition_facts", [int(munition["game_stats"]["damage"]),
		Texts.t("briefing.guidance_" + str(munition["game_stats"]["guidance"]))])
	names.add_child(detail)
	var count := int(_loadout.get(munition_id, 0))
	var minus := _button("", &"")
	minus.text = "−"
	minus.disabled = count == 0
	minus.pressed.connect(change_count.bind(munition_id, -1))
	row.add_child(minus)
	var number := _label("", &"KitAccent" if count > 0 else &"KitMuted")
	number.text = str(count)
	number.custom_minimum_size = Vector2(UiTokens.px(36), 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(number)
	var plus := _button("", &"")
	plus.text = "+"
	plus.disabled = not _can_add(munition_id)
	plus.pressed.connect(change_count.bind(munition_id, 1))
	row.add_child(plus)
	var full := _button("prep.fill", &"")
	full.disabled = plus.disabled
	full.pressed.connect(fill.bind(munition_id))
	row.add_child(full)
	for button: Button in [minus, plus]:
		button.custom_minimum_size = Vector2(UiTokens.px(40), 0)


func _hp(uid: String) -> int:
	return _aircraft.hp if uid == _roster.current_uid else int(_roster.get_entry(uid)["hp"])


## Seçilememe nedeni; yedek seçerken düşen uçak da "lost" sayılır.
func _block_reason(uid: String) -> String:
	var reason: String = _roster.block_reason(uid)
	return "lost" if reason == "" and forced and uid == _roster.current_uid else reason


func _box(box: Variant, gap: int) -> Variant:
	box.add_theme_constant_override("separation", UiTokens.px(gap))
	return box


func _label(key: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = Texts.t(key) if key != "" else ""
	label.theme_type_variation = variation
	return label


func _button(key: String, variation: StringName) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = variation
	button.text = Texts.t(key) if key != "" else ""
	return button
