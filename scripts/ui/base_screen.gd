extends Control
## Üs ekranı (KURALLAR §27): üs günü, hangar doluluğu ve üç bölüm (kullanımda, bakımda, tedarik
## hattında; her bölüm uçak tipine göre gruplu, tip başına adet), sipariş kartı, görev geçmişi ve en iyi puanlar.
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
const SECTIONS := ["in_use", "maintenance", "supply"]
const SECTION_WIDTHS := {"in_use": 1.45, "maintenance": 1.0, "supply": 1.0}   # kullanımdaki satırda düğme de var
const SECTION_COLORS := {"in_use": Color(0.45, 0.95, 0.7), "maintenance": Color(1.0, 0.72, 0.35),
	"supply": Color(0.5, 0.78, 1.0)}

## Menü yüklenmiş kataloğu verir; verilmezse (doğrudan açılırsa) ekran kendisi yükler.
var catalog: RefCounted = null

var state: RefCounted    # FleetState
var _day_label: Label
var _credits_label: Label
var _hangar: VBoxContainer
var _info: VBoxContainer
var _sections := {}         # bölüm anahtarı -> {heading, list}
var _capacity_bar: ProgressBar
var _capacity_label: Label
var _order_box: VBoxContainer
var _select_buttons := {}   # uid -> Button
var _next_day_button: Button
var _order_button: Button
var _order_picker: OptionButton
var _order_info_button: Button
var _info_card: AcceptDialog
var _order_type := ""   # sipariş için seçili tip
var _back_button: Button
var _report_label: Label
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
	# Son komutun sonucu ("Sonraki Gün", sipariş); boşken yer kaplamaz.
	_report_label = Label.new()
	_report_label.add_theme_color_override("font_color", UiTheme.ACCENT)
	_report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_label.visible = false
	column.add_child(_report_label)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	# Sol: hangar doluluğu ve üç bölüm (kullanımda, bakımda, tedarik hattında)
	var hangar_frame := PanelContainer.new()
	hangar_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hangar_frame.size_flags_stretch_ratio = 2.3
	body.add_child(hangar_frame)
	_hangar = VBoxContainer.new()
	_hangar.add_theme_constant_override("separation", 10)
	hangar_frame.add_child(_hangar)
	var capacity_row := HBoxContainer.new()
	capacity_row.add_theme_constant_override("separation", 16)
	_hangar.add_child(capacity_row)
	var hangar_title := Label.new()
	hangar_title.text = Texts.t("base.hangar_title")
	hangar_title.theme_type_variation = &"HeaderLabel"
	hangar_title.add_theme_font_size_override("font_size", 22)
	capacity_row.add_child(hangar_title)
	_capacity_bar = ProgressBar.new()
	_capacity_bar.show_percentage = false
	_capacity_bar.custom_minimum_size = Vector2(160, 14)
	_capacity_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	capacity_row.add_child(_capacity_bar)
	_capacity_label = Label.new()
	capacity_row.add_child(_capacity_label)
	var sections := HBoxContainer.new()
	sections.add_theme_constant_override("separation", 12)
	sections.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hangar.add_child(sections)
	for key in SECTIONS:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_stretch_ratio = SECTION_WIDTHS[key]
		box.add_theme_constant_override("separation", 6)
		sections.add_child(box)
		var heading := Label.new()
		heading.add_theme_font_size_override("font_size", 19)
		heading.add_theme_color_override("font_color", SECTION_COLORS[key])
		box.add_child(heading)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		box.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 8)
		scroll.add_child(list)
		_sections[key] = {"heading": heading, "list": list}
	# Sağ: sipariş kartı, görev geçmişi ve en iyi puanlar
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 12)
	body.add_child(side)
	var order_frame := PanelContainer.new()
	side.add_child(order_frame)
	_order_box = VBoxContainer.new()
	_order_box.add_theme_constant_override("separation", 6)
	order_frame.add_child(_order_box)
	var info_frame := PanelContainer.new()
	info_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(info_frame)
	var info_scroll := ScrollContainer.new()
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_frame.add_child(info_scroll)
	_info = VBoxContainer.new()
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.add_theme_constant_override("separation", 4)
	info_scroll.add_child(_info)


func _refresh() -> void:
	_day_label.text = Texts.t("base.day", [state.day])
	_credits_label.text = Texts.t("base.credits", [state.credits])
	_select_buttons = {}
	var limit := int(catalog.settings["fleet_settings"]["max_aircraft"])
	var owned: int = state.aircraft.size()
	_capacity_bar.max_value = limit
	_capacity_bar.value = owned + state.deliveries.size()
	_capacity_label.text = Texts.t("base.capacity", [owned, limit, state.deliveries.size()])
	var usable: Array = state.aircraft.filter(func(e): return int(e["repair_days"]) <= 0)
	var repairing: Array = state.aircraft.filter(func(e): return int(e["repair_days"]) > 0)
	_fill_section("in_use", usable, _add_ready_row)
	_fill_section("maintenance", repairing, _add_repair_row)
	_fill_section("supply", state.deliveries, _add_delivery_row)
	_clear(_order_box)
	_add_order_button()
	_clear(_info)
	_add_heading(_info, Texts.t("base.history"))
	if state.history.is_empty():
		_add_label(_info, Texts.t("base.history_empty"))
	for i in range(state.history.size() - 1, maxi(-1, state.history.size() - 1 - HISTORY_ROWS), -1):
		var item: Dictionary = state.history[i]
		var line := _add_label(_info, Texts.t("base.history_row", [int(item.get("day", 0)), str(item.get("aircraft_name", "?")),
			_mission_name(str(item.get("mission_id", ""))),
			Texts.t("base.success" if item.get("success", false) else "base.failure"), int(item.get("score", 0))]))
		line.add_theme_color_override("font_color", Color(0.75, 0.95, 0.8) if item.get("success", false) else Color(1.0, 0.7, 0.62))
	_add_heading(_info, Texts.t("base.best"))
	for mission in catalog.get_all_missions():
		var best: Variant = state.best_scores.get(mission["id"])
		_add_label(_info, Texts.t("base.best_row", [mission["display_name"], str(best) if best != null else "—"]))


## Bir bölümü uçak tipine göre gruplar: tip adı, adet etiketi ve Bilgi; altında her uçağın satırı.
## Tipler katalog sırasıyla dizilir.
func _fill_section(key: String, entries: Array, add_row: Callable) -> void:
	var section: Dictionary = _sections[key]
	var list: VBoxContainer = section["list"]
	_clear(list)
	section["heading"].text = Texts.t("base.section_" + key, [entries.size()])
	if entries.is_empty():
		var empty := _add_label(list, Texts.t("base.section_empty_" + key))
		empty.add_theme_color_override("font_color", Color(0.6, 0.68, 0.7))
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	for type in catalog.get_all_aircraft():
		var group := entries.filter(func(e): return e["type_id"] == type["id"])
		if group.is_empty():
			continue
		var card := PanelContainer.new()
		card.theme_type_variation = &"CardPanel"
		list.add_child(card)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 4)
		card.add_child(rows)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		rows.add_child(head)
		var type_label := Label.new()
		type_label.text = str(type["display_name"])
		type_label.add_theme_font_size_override("font_size", 17)
		type_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		type_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # dar sütunda alt satıra geçer
		head.add_child(type_label)
		var count := Label.new()
		count.text = Texts.t("base.type_count", [group.size()])
		count.add_theme_color_override("font_color", SECTION_COLORS[key])
		head.add_child(count)
		var info := Button.new()
		info.text = Texts.t("info_card.button")
		info.pressed.connect(func(): _info_card.show_aircraft(type))
		head.add_child(info)
		for entry in group:
			add_row.call(rows, entry, type)


func _add_ready_row(parent: Control, entry: Dictionary, type: Dictionary) -> void:
	var row := _row(parent, Texts.t("base.ready_row", [entry["name"], int(entry["hp"]), int(type["game_stats"]["hp"])]))
	var select := Button.new()
	select.text = Texts.t("base.select")
	select.theme_type_variation = &"PrimaryButton"
	select.pressed.connect(_on_select_pressed.bind(str(entry["uid"])))
	row.add_child(select)
	_select_buttons[entry["uid"]] = select


func _add_repair_row(parent: Control, entry: Dictionary, type: Dictionary) -> void:
	var row := _row(parent, Texts.t("base.repair_row", [entry["name"], int(entry["hp"]), int(type["game_stats"]["hp"]),
		int(entry["repair_days"])]))
	row.get_child(0).add_theme_color_override("font_color", SECTION_COLORS["maintenance"])


func _add_delivery_row(parent: Control, delivery: Dictionary, _type: Dictionary) -> void:
	_row(parent, Texts.t("base.delivery_row", [int(delivery["days_left"])]))


func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # dar sütunda kesilmez, alt satıra geçer
	label.tooltip_text = text
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	return row


## Sipariş kartı: tip seçimi, tipin değerleri ve sipariş düğmesi.
func _add_order_button() -> void:
	var rules: Dictionary = catalog.settings["fleet_settings"]
	if _order_type == "":
		_order_type = str(rules["aircraft_id"])
	_add_heading(_order_box, Texts.t("base.order_title"))
	var picker_row := HBoxContainer.new()
	picker_row.add_theme_constant_override("separation", 12)
	_order_box.add_child(picker_row)
	_order_picker = OptionButton.new()
	_order_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	var stats_label := _add_label(_order_box, Texts.t("base.order_stats", [int(stats["hp"]), int(stats["move_speed"]),
		roundi(float(stats["energy"]) / float(stats["energy_per_second"]) / 60.0),
		int(stats["equipment_slots"]), int(data["sensors"]["camera_range"])]))
	stats_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.88))
	var reason: String = FleetRules.order_block_reason(state, catalog, _order_type)
	_order_button = Button.new()
	_order_button.text = Texts.t("base.order", [int(data["price"]), int(rules["replacement_days"])])
	_order_button.disabled = reason != ""
	_order_button.pressed.connect(_on_order_pressed)
	_order_box.add_child(_order_button)
	if reason == "full":
		_add_label(_order_box, Texts.t("base.order_full", [int(rules["max_aircraft"])]))
	elif reason == "credits":
		_add_label(_order_box, Texts.t("base.order_credits"))


func _on_order_type_selected(index: int) -> void:
	_order_type = str(_order_picker.get_item_metadata(index))
	_sfx.play("click")
	_refresh.call_deferred()   # seçici kendi sinyali içinde silinmesin


func _on_order_pressed() -> void:
	if not FleetRules.order_aircraft(state, catalog, _order_type):
		return
	_sfx.play("click")
	SaveService.save(state)
	_show_report(Texts.t("base.order_done", [catalog.get_aircraft(_order_type)["display_name"],
		int(catalog.settings["fleet_settings"]["replacement_days"])]))
	_refresh()


func _show_report(text: String) -> void:
	_report_label.text = text
	_report_label.visible = text != ""


func get_report() -> String:
	return _report_label.text


func _on_select_pressed(uid: String) -> void:
	var entry: Dictionary = state.get_aircraft(uid)
	if entry.is_empty() or int(entry["repair_days"]) > 0:
		return
	_sfx.play("click")
	SceneFlow.go_to_preparation(get_tree(), catalog, "", uid)


func _on_next_day_pressed() -> void:
	var repairing: int = state.aircraft.filter(func(e): return int(e["repair_days"]) > 0).size()
	var owned: int = state.aircraft.size()
	var pending: int = state.deliveries.size()
	FleetRules.advance_day(state, catalog)
	SaveService.save(state)
	# Gün raporu: tamiri biten, teslim edilen ve (tıkanma önleminden) yola çıkan uçaklar.
	var arrived: int = state.aircraft.size() - owned
	var repaired: int = repairing - state.aircraft.filter(func(e): return int(e["repair_days"]) > 0).size()
	var parts := PackedStringArray()
	if repaired > 0:
		parts.append(Texts.t("base.day_repaired", [repaired]))
	if arrived > 0:
		parts.append(Texts.t("base.day_arrived", [arrived]))
	if state.deliveries.size() > pending - arrived:
		parts.append(Texts.t("base.day_emergency"))
	var report := Texts.t("base.day_report", [state.day])
	if not parts.is_empty():
		report = report.trim_suffix(".") + ": " + " · ".join(parts) + "."
	_show_report(report)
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


func _add_label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)
