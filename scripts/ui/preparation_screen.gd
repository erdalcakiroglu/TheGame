extends Control
## Görev hazırlığı: ekipman (mühimmat) seçimi. Seçim bitince görev sahnesini yükleme bilgisiyle başlatır.
## Oyun durumunu değiştirmez; yalnızca yükleme listesi üretip göreve verir.

const Daytime := preload("res://scripts/view3d/daytime.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const DifficultyRules := preload("res://scripts/systems/difficulty_rules.gd")
const InfoCard := preload("res://scripts/ui/info_card.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CommandBackground := preload("res://scripts/ui/command_background.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const MissionScene := preload("res://scenes/mission/mission_scene.tscn")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")

## Menü yüklenmiş kataloğu verir; verilmezse (doğrudan açılırsa) hazırlık ekranı kendisi yükler.
var catalog: RefCounted = null
## Sonuç ekranından dönülürse son oynanan görev; boşsa ayarlardaki başlangıç görevi.
var mission_id := ""
## Sonuç ekranından dönülürse son seçilen zorluk; boşsa ayarlardaki başlangıç zorluğu.
var difficulty_id := ""
## Hangardan seçilen uçağın kimliği; boşsa (doğrudan açılış) varsayılan tip kullanılır.
var aircraft_uid := ""
var _aircraft_name := ""
var _credits := -1   # hangar dışında kredi sınırı yoktur
var _credit_label: Label
var _info_card: AcceptDialog
var _aircraft_info_button: Button
var _info_buttons := {}   # mühimmat_id -> Button
var _equipment: Array = []

var _catalog: RefCounted
var _slots := 0
var _loadout := {}                 # mühimmat_id -> adet
var _count_labels := {}            # mühimmat_id -> Label
var _plus_buttons := {}            # mühimmat_id -> Button
var _minus_buttons := {}           # mühimmat_id -> Button
var _fill_buttons := {}            # mühimmat_id -> Button
var _capacity_label: Label
var _hint_label: Label
var _start_button: Button
var _weather_picker: OptionButton
var _daytime_picker: OptionButton
var _difficulty_picker: OptionButton
var _difficulty_info: Label
var _mission_picker: OptionButton
var _mission_description: Label
var _back_button: Button


func _ready() -> void:
	UiTheme.apply()
	_catalog = catalog
	if _catalog == null:
		_catalog = CatalogLoader.new()
		if not _catalog.load_all():
			_show_errors(_catalog.errors)
			return
	var locale_error := Texts.load_locale(str(_catalog.settings["locale"]))
	if locale_error != "":
		_show_errors(PackedStringArray([locale_error]))
		return
	var type_id := str(_catalog.settings["start_aircraft_id"])
	var entry: Dictionary = {}
	if aircraft_uid != "":
		var state: RefCounted = SaveService.load_or_create(_catalog)["state"]
		entry = state.get_aircraft(aircraft_uid)
		_credits = state.credits
		if not entry.is_empty():
			type_id = str(entry["type_id"])
	var aircraft: Dictionary = _catalog.get_aircraft(type_id)
	_aircraft_name = str(entry.get("name", ""))
	_slots = int(aircraft["game_stats"]["equipment_slots"])
	_equipment = aircraft["equipment_ids"]
	_build_ui(aircraft)
	var sfx := SfxPlayer.new()
	sfx.setup(_catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	_refresh()


func _build_ui(aircraft: Dictionary) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(CommandBackground.new())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	# İki sütun: solda görev ve koşullar, sağda araç ve ekipman.
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	center.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size = Vector2(430, 0)
	var left_frame := PanelContainer.new()
	columns.add_child(left_frame)
	left_frame.add_child(left)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(700, 0)
	var right_frame := PanelContainer.new()
	columns.add_child(right_frame)
	right_frame.add_child(column)
	_info_card = InfoCard.new()
	add_child(_info_card)

	var title := Label.new()
	title.text = Texts.t("prep.title")
	title.theme_type_variation = &"HeaderLabel"
	title.add_theme_font_size_override("font_size", 32)
	left.add_child(title)
	_add_mission_picker(left)
	var weather_label := Label.new()
	weather_label.text = Texts.t("prep.weather")
	weather_label.theme_type_variation = &"HeaderLabel"
	weather_label.add_theme_font_size_override("font_size", 20)
	left.add_child(weather_label)
	_weather_picker = OptionButton.new()
	var start_weather := str(_catalog.settings["start_weather_id"])
	for weather in _catalog.get_all_weather():
		_weather_picker.add_item(str(weather["display_name"]))
		_weather_picker.set_item_metadata(_weather_picker.item_count - 1, str(weather["id"]))
		if weather["id"] == start_weather:
			_weather_picker.select(_weather_picker.item_count - 1)
	left.add_child(_weather_picker)
	_add_daytime_picker(left)
	_add_difficulty_picker(left)
	_difficulty_info = Label.new()
	_difficulty_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_difficulty_info.custom_minimum_size = Vector2(430, 0)
	left.add_child(_difficulty_info)
	# Görev değişince zorluk etkisi ve mühimmat zorunluluğu da değişir.
	_mission_picker.item_selected.connect(func(_i):
		_show_difficulty_info()
		_refresh())
	_show_difficulty_info()

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	var aircraft_label := Label.new()
	aircraft_label.text = Texts.t("prep.aircraft", [aircraft["display_name"] if _aircraft_name == ""
		else "%s — %s" % [_aircraft_name, aircraft["display_name"]]])
	aircraft_label.theme_type_variation = &"HeaderLabel"
	aircraft_label.add_theme_font_size_override("font_size", 20)
	aircraft_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(aircraft_label)
	_aircraft_info_button = Button.new()
	_aircraft_info_button.text = Texts.t("info_card.button")
	_aircraft_info_button.pressed.connect(func(): _info_card.show_aircraft(aircraft))
	header.add_child(_aircraft_info_button)
	var equipment_label := Label.new()
	equipment_label.text = Texts.t("prep.equipment")
	equipment_label.theme_type_variation = &"HeaderLabel"
	equipment_label.add_theme_font_size_override("font_size", 20)
	column.add_child(equipment_label)
	for equipment_id in aircraft["equipment_ids"]:
		_add_munition_row(column, str(equipment_id))
	_capacity_label = Label.new()
	column.add_child(_capacity_label)
	_credit_label = Label.new()
	_credit_label.visible = _credits >= 0
	column.add_child(_credit_label)
	_hint_label = Label.new()
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	column.add_child(_hint_label)
	_back_button = Button.new()
	_back_button.text = Texts.t("prep.back")
	_back_button.pressed.connect(func(): SceneFlow.go_to_base(get_tree(), _catalog))
	_start_button = Button.new()
	_start_button.text = Texts.t("prep.start")
	_start_button.theme_type_variation = &"PrimaryButton"
	_start_button.pressed.connect(_on_start_pressed)
	column.add_child(_start_button)
	column.add_child(_back_button)


func _add_mission_picker(parent: Control) -> void:
	var header := Label.new()
	header.text = Texts.t("prep.mission")
	header.theme_type_variation = &"HeaderLabel"
	header.add_theme_font_size_override("font_size", 20)
	parent.add_child(header)
	_mission_picker = OptionButton.new()
	parent.add_child(_mission_picker)
	var selected := mission_id if mission_id != "" else str(_catalog.get_all_missions()[0]["id"])
	for mission in _catalog.get_all_missions():
		_mission_picker.add_item(str(mission["display_name"]))
		_mission_picker.set_item_metadata(_mission_picker.item_count - 1, str(mission["id"]))
		if mission["id"] == selected:
			_mission_picker.select(_mission_picker.item_count - 1)
	_mission_description = Label.new()
	_mission_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_description.custom_minimum_size = Vector2(430, 80)
	parent.add_child(_mission_description)
	_mission_picker.item_selected.connect(func(_i): _show_mission_description())
	_show_mission_description()


## Gün saati yalnızca görünümdür; görüntü ayarları gibi seçenek olarak kaydedilir.
func _add_daytime_picker(parent: Control) -> void:
	var header := Label.new()
	header.text = Texts.t("prep.daytime")
	header.theme_type_variation = &"HeaderLabel"
	header.add_theme_font_size_override("font_size", 20)
	parent.add_child(header)
	_daytime_picker = OptionButton.new()
	parent.add_child(_daytime_picker)
	var settings: Dictionary = ViewSettings.read()["daytime"]
	var selected := Daytime.current_id(settings)
	for level in settings["levels"]:
		_daytime_picker.add_item(Texts.t("daytime.%s" % level["id"]))
		_daytime_picker.set_item_metadata(_daytime_picker.item_count - 1, str(level["id"]))
		if level["id"] == selected:
			_daytime_picker.select(_daytime_picker.item_count - 1)
	_daytime_picker.item_selected.connect(func(index: int):
		OptionsService.save_daytime(str(_daytime_picker.get_item_metadata(index))))


func _add_difficulty_picker(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var header := Label.new()
	header.text = Texts.t("prep.difficulty")
	header.theme_type_variation = &"HeaderLabel"
	header.add_theme_font_size_override("font_size", 20)
	box.add_child(header)
	_difficulty_picker = OptionButton.new()
	box.add_child(_difficulty_picker)
	var selected := difficulty_id if difficulty_id != "" else str(_catalog.settings["start_difficulty_id"])
	for level in _catalog.get_all_difficulties():
		_difficulty_picker.add_item(str(level["display_name"]))
		_difficulty_picker.set_item_metadata(_difficulty_picker.item_count - 1, str(level["id"]))
		if level["id"] == selected:
			_difficulty_picker.select(_difficulty_picker.item_count - 1)
	_difficulty_picker.item_selected.connect(func(_i): _show_difficulty_info())


func _selected_difficulty_id() -> String:
	return str(_difficulty_picker.get_item_metadata(_difficulty_picker.selected))


## Seçili zorluğun bu görevdeki etkisi.
func _show_difficulty_info() -> void:
	var mission: Dictionary = _catalog.get_mission(_selected_mission_id())
	if not DifficultyRules.mission_has_defense(mission):
		_difficulty_info.text = Texts.t("prep.difficulty_none")
		return
	var data: Dictionary = _catalog.get_air_defense(str(mission["air_defense_spawns"][0]["defense_id"]))
	var stats := DifficultyRules.defense_stats(data["game_stats"], _catalog.get_difficulty(_selected_difficulty_id()))
	_difficulty_info.text = Texts.t("prep.difficulty_info", [roundi(stats["hit_chance"]), roundi(stats["fire_interval"]),
		String.num(DifficultyRules.reward_multiplier(_catalog, _selected_mission_id(), _selected_difficulty_id()), 2)])


func _selected_mission_id() -> String:
	return str(_mission_picker.get_item_metadata(_mission_picker.selected))


func _show_mission_description() -> void:
	_mission_description.text = str(_catalog.get_mission(_selected_mission_id())["description"])


func _add_munition_row(parent: Control, munition_id: String) -> void:
	var munition: Dictionary = _catalog.get_munition(munition_id)
	var stats: Dictionary = munition["game_stats"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var name_label := Label.new()
	name_label.text = Texts.t("prep.munition_row", [munition["display_name"], int(stats["damage"]), int(stats["base_hit_chance"]),
		int(stats["range"]), int(stats["capacity_cost"]), int(stats["credit_cost"])])
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var minus := Button.new()
	minus.text = "−"
	minus.pressed.connect(_change_count.bind(munition_id, -1))
	row.add_child(minus)
	var count := Label.new()
	count.custom_minimum_size = Vector2(32, 0)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(count)
	var plus := Button.new()
	plus.text = "+"
	plus.pressed.connect(_change_count.bind(munition_id, 1))
	row.add_child(plus)
	var fill := Button.new()
	fill.text = Texts.t("prep.fill")
	fill.pressed.connect(_fill.bind(munition_id))
	row.add_child(fill)
	_fill_buttons[munition_id] = fill
	var info := Button.new()
	info.text = Texts.t("info_card.button")
	info.pressed.connect(func(): _info_card.show_munition(munition))
	row.add_child(info)
	_info_buttons[munition_id] = info
	_count_labels[munition_id] = count
	_minus_buttons[munition_id] = minus
	_plus_buttons[munition_id] = plus


func _change_count(munition_id: String, delta: int) -> void:
	var current := int(_loadout.get(munition_id, 0))
	if delta > 0 and not _can_add(munition_id):
		return
	if delta < 0 and current == 0:
		return
	_loadout[munition_id] = current + delta
	_refresh()


## Kalan kapasiteyi bu mühimmatla doldurur.
func _fill(munition_id: String) -> void:
	while _can_add(munition_id):
		_loadout[munition_id] = int(_loadout.get(munition_id, 0)) + 1
	_refresh()


## Yuva ve (hangar görevinde) kredi sınırı.
func _can_add(munition_id: String) -> bool:
	if not _equipment.has(munition_id):
		return false
	if not LoadoutRules.can_add(_loadout, munition_id, _catalog, _slots):
		return false
	if _credits < 0:
		return true
	var price := int(_catalog.get_munition(munition_id)["game_stats"]["credit_cost"])
	return LoadoutRules.credit_cost(_loadout, _catalog) + price <= _credits


func _refresh() -> void:
	for munition_id in _count_labels:
		_count_labels[munition_id].text = str(int(_loadout.get(munition_id, 0)))
		_minus_buttons[munition_id].disabled = int(_loadout.get(munition_id, 0)) == 0
		_plus_buttons[munition_id].disabled = not _can_add(munition_id)
		_fill_buttons[munition_id].disabled = _plus_buttons[munition_id].disabled
	_capacity_label.text = Texts.t("prep.capacity", [LoadoutRules.total_cost(_loadout, _catalog), _slots])
	_credit_label.text = Texts.t("prep.credits", [LoadoutRules.credit_cost(_loadout, _catalog), _credits])
	var empty := LoadoutRules.count(_loadout) == 0
	# Keşif görevinde atış gerekmez: mühimmatsız kalkılabilir.
	var recon: bool = str(_catalog.get_mission(_selected_mission_id())["objective"]) == "recon"
	_hint_label.text = Texts.t("prep.recon_no_ammo" if recon else "prep.need_one") if empty else ""
	_hint_label.visible = empty
	_start_button.disabled = empty and not recon


func _on_start_pressed() -> void:
	SceneFlow.start_mission(get_tree(), _catalog, _loadout, str(_weather_picker.get_item_metadata(_weather_picker.selected)),
		_selected_mission_id(), aircraft_uid, _selected_difficulty_id())


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)
