extends Control
## Üs ekranı: üs günü, hangar (uçak seçimi), yoldaki uçaklar, görev geçmişi ve en iyi puanlar.
## Kaydı okur; "Sonraki Gün" ve "Uçak Sipariş Et" komutları dışında kalıcı durumu değiştirmez.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const InfoCard := preload("res://scripts/ui/info_card.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CommandBackground := preload("res://scripts/ui/command_background.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")

const HISTORY_ROWS := 5

## Menü yüklenmiş kataloğu verir; verilmezse (doğrudan açılırsa) ekran kendisi yükler.
var catalog: RefCounted = null

var state: RefCounted    # FleetState
var _day_label: Label
var _credits_label: Label
var _hangar: VBoxContainer
var _info: VBoxContainer
var _select_buttons := {}   # uid -> Button
var _next_day_button: Button
var _order_button: Button
var _order_picker: OptionButton
var _order_info_button: Button
var _info_card: AcceptDialog
var _order_type := ""   # sipariş için seçili tip
var _back_button: Button
var _sfx: Node


func _ready() -> void:
	UiTheme.apply()
	if catalog == null:
		catalog = CatalogLoader.new()
		if not catalog.load_all():
			_show_errors(catalog.errors)
			return
	var locale_error := Texts.load_locale(str(catalog.settings["locale"]))
	if locale_error != "":
		_show_errors(PackedStringArray([locale_error]))
		return
	state = SaveService.load_or_create(catalog)["state"]
	_build_ui()
	_info_card = InfoCard.new()
	add_child(_info_card)
	_sfx = SfxPlayer.new()
	_sfx.setup(catalog)
	add_child(_sfx)
	_next_day_button.pressed.connect(func(): _sfx.play("click"))
	_back_button.pressed.connect(func(): _sfx.play("click"))
	_refresh()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(CommandBackground.new())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 24)
	column.add_child(header)
	var title := Label.new()
	title.text = Texts.t("base.title")
	title.theme_type_variation = &"HeaderLabel"
	title.add_theme_font_size_override("font_size", 36)
	header.add_child(title)
	_day_label = Label.new()
	_day_label.add_theme_font_size_override("font_size", 24)
	header.add_child(_day_label)
	_credits_label = Label.new()
	_credits_label.add_theme_font_size_override("font_size", 24)
	_credits_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_credits_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_credits_label)
	_next_day_button = Button.new()
	_next_day_button.text = Texts.t("base.next_day")
	_next_day_button.pressed.connect(_on_next_day_pressed)
	header.add_child(_next_day_button)
	_back_button = Button.new()
	_back_button.text = Texts.t("result.to_menu")
	_back_button.pressed.connect(func(): SceneFlow.go_to_menu(get_tree()))
	header.add_child(_back_button)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_hangar = VBoxContainer.new()
	_hangar.add_theme_constant_override("separation", 6)
	var hangar_frame := PanelContainer.new()
	hangar_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hangar_frame.size_flags_stretch_ratio = 1.6
	body.add_child(hangar_frame)
	hangar_frame.add_child(_hangar)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 6)
	var info_frame := PanelContainer.new()
	info_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(info_frame)
	info_frame.add_child(_info)


func _refresh() -> void:
	_day_label.text = Texts.t("base.day", [state.day])
	_credits_label.text = Texts.t("base.credits", [state.credits])
	_clear(_hangar)
	_clear(_info)
	_select_buttons = {}
	_add_heading(_hangar, Texts.t("base.hangar", [state.aircraft.size()]))
	for entry in state.aircraft:
		_add_aircraft_row(entry)
	if state.aircraft.is_empty():
		_add_label(_hangar, Texts.t("base.hangar_empty"))
	for delivery in state.deliveries:
		_add_label(_hangar, Texts.t("base.delivery", [catalog.get_aircraft(delivery["type_id"])["display_name"],
			delivery["days_left"]]))
	_add_order_button()
	_add_heading(_info, Texts.t("base.history"))
	if state.history.is_empty():
		_add_label(_info, Texts.t("base.history_empty"))
	for i in range(state.history.size() - 1, maxi(-1, state.history.size() - 1 - HISTORY_ROWS), -1):
		var item: Dictionary = state.history[i]
		_add_label(_info, Texts.t("base.history_row", [int(item.get("day", 0)), str(item.get("aircraft_name", "?")),
			_mission_name(str(item.get("mission_id", ""))),
			Texts.t("base.success" if item.get("success", false) else "base.failure"), int(item.get("score", 0))]))
	_add_heading(_info, Texts.t("base.best"))
	for mission in catalog.get_all_missions():
		var best: Variant = state.best_scores.get(mission["id"])
		_add_label(_info, Texts.t("base.best_row", [mission["display_name"], str(best) if best != null else "—"]))


func _add_aircraft_row(entry: Dictionary) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	_hangar.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var type: Dictionary = catalog.get_aircraft(entry["type_id"])
	var repairing: bool = int(entry["repair_days"]) > 0
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = Texts.t("base.aircraft_row", [entry["name"], type["display_name"], int(entry["hp"]),
		int(type["game_stats"]["hp"]),
		Texts.t("base.repairing", [int(entry["repair_days"])]) if repairing else Texts.t("base.ready")])
	if repairing:
		label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.35))
	row.add_child(label)
	var select := Button.new()
	select.text = Texts.t("base.select")
	select.disabled = repairing   # tamirdeki uçak seçilemez
	select.pressed.connect(_on_select_pressed.bind(str(entry["uid"])))
	row.add_child(select)
	_select_buttons[entry["uid"]] = select
	var info := Button.new()
	info.text = Texts.t("info_card.button")
	info.pressed.connect(func(): _info_card.show_aircraft(type))
	row.add_child(info)


## Sipariş bölümü: tip seçimi, tipin değerleri ve sipariş düğmesi.
func _add_order_button() -> void:
	var rules: Dictionary = catalog.settings["fleet_settings"]
	if _order_type == "":
		_order_type = str(rules["aircraft_id"])
	var picker_row := HBoxContainer.new()
	picker_row.add_theme_constant_override("separation", 12)
	_hangar.add_child(picker_row)
	_order_picker = OptionButton.new()
	for type in catalog.get_all_aircraft():
		_order_picker.add_item(str(type["display_name"]))
		_order_picker.set_item_metadata(_order_picker.item_count - 1, str(type["id"]))
		if type["id"] == _order_type:
			_order_picker.select(_order_picker.item_count - 1)
	_order_picker.item_selected.connect(_on_order_type_selected)
	picker_row.add_child(_order_picker)
	_order_info_button = Button.new()
	_order_info_button.text = Texts.t("info_card.button")
	_order_info_button.pressed.connect(func(): _info_card.show_aircraft(catalog.get_aircraft(_order_type)))
	picker_row.add_child(_order_info_button)
	var data: Dictionary = catalog.get_aircraft(_order_type)
	var stats: Dictionary = data["game_stats"]
	_add_label(_hangar, Texts.t("base.order_stats", [int(stats["hp"]), int(stats["move_speed"]),
		roundi(float(stats["energy"]) / float(stats["energy_per_second"]) / 60.0),
		int(stats["equipment_slots"]), int(data["sensors"]["camera_range"])]))
	var reason: String = FleetRules.order_block_reason(state, catalog, _order_type)
	_order_button = Button.new()
	_order_button.text = Texts.t("base.order", [int(data["price"]), int(rules["replacement_days"])])
	_order_button.disabled = reason != ""
	_order_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_order_button.pressed.connect(_on_order_pressed)
	_hangar.add_child(_order_button)
	if reason == "full":
		_add_label(_hangar, Texts.t("base.order_full", [int(rules["max_aircraft"])]))
	elif reason == "credits":
		_add_label(_hangar, Texts.t("base.order_credits"))


func _on_order_type_selected(index: int) -> void:
	_order_type = str(_order_picker.get_item_metadata(index))
	_sfx.play("click")
	_refresh.call_deferred()   # seçici kendi sinyali içinde silinmesin


func _on_order_pressed() -> void:
	if not FleetRules.order_aircraft(state, catalog, _order_type):
		return
	_sfx.play("click")
	SaveService.save(state)
	_refresh()


func _on_select_pressed(uid: String) -> void:
	var entry: Dictionary = state.get_aircraft(uid)
	if entry.is_empty() or int(entry["repair_days"]) > 0:
		return
	_sfx.play("click")
	SceneFlow.go_to_preparation(get_tree(), catalog, "", uid)


func _on_next_day_pressed() -> void:
	FleetRules.advance_day(state, catalog)
	SaveService.save(state)
	_refresh()


func _mission_name(mission_id: String) -> String:
	var mission: Dictionary = catalog.get_mission(mission_id)
	return str(mission.get("display_name", mission_id))


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _add_heading(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"HeaderLabel"
	label.add_theme_font_size_override("font_size", 22)
	parent.add_child(label)


func _add_label(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	parent.add_child(label)


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)
