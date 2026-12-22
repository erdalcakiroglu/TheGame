extends Control
## Görev Hazırlığı (UI/UX v2.0 §23, UI-06): eski hazırlık ekranının bütün işlevleri tek başlatma noktalı
## üç bölgede. Solda görev (seçim, harita görseli, derece, açıklama) ve ortam (hava, gün saati, zorluk),
## ortada uçak (3D önizleme, filodan hazır uçak seçimi, gövde), sağda ekipman kartları (− adet +, Doldur,
## Bilgi), kapasite, yükleme bedeli ve doğrulama; altta Geri, seçim özeti ve "Görevi Başlat".
## Kurallar mevcut sistemlerden gelir (LoadoutRules, DifficultyRules); ekran ikinci bir kural motoru değildir.
## Taslak seçimler kaydı değiştirmez; ücret, eskisi gibi görev sonunda ve yalnız kullanılan mühimmat için alınır.
## Gün saati seçimi eskisi gibi hemen seçeneklere yazılır (görüntü ayarıdır).

const RealRange := preload("res://scripts/systems/real_range.gd")
const ReleaseEnvelope := preload("res://scripts/systems/release_envelope.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SuspendedMission := preload("res://scripts/core/suspended_mission.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const DifficultyRules := preload("res://scripts/systems/difficulty_rules.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const InfoCard := preload("res://scripts/ui/info_card.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const Daytime := preload("res://scripts/view3d/daytime.gd")
const MissionConditions := preload("res://scripts/systems/mission_conditions.gd")
const MissionMaps := preload("res://scripts/view3d/mission_maps.gd")
const AircraftThumbnails := preload("res://scripts/view3d/aircraft_thumbnails.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")
const EmptyState := preload("res://scripts/ui/kit/components/empty_state.gd")
const Toast := preload("res://scripts/ui/kit/components/toast.gd")
const AircraftPreview := preload("res://scripts/ui/kit/components/aircraft_preview.gd")

const GRADE_KINDS := {"easy": StatusChip.Kind.SUCCESS, "medium": StatusChip.Kind.WARNING, "hard": StatusChip.Kind.FAILED}
const STEPS := ["mission", "aircraft", "equipment", "confirm"]

## SceneFlow verir: katalog, başta seçili görev, uçak, zorluk ve geri dönülecek ekran.
var catalog: RefCounted = null
var mission_id := ""
var aircraft_uid := ""
var difficulty_id := ""
var origin := ""                # "missions" | "hangar" | boş (üs)

var state: RefCounted
var loadout := {}               # mühimmat_id -> adet (taslak)
var weather_id := ""
var daytime_id := ""
var notice := ""                # açılışta gösterilen bildirim (ör. istenen uçak hazır değil)

var shell: Control
var mission_picker: OptionButton
var mission_preview: TextureRect
var grade_chip: PanelContainer
var objective_chip: PanelContainer
var description_label: Label
var _description_scroll: ScrollContainer
const DESCRIPTION_MAX_HEIGHT := 104.0   # açıklama alanının en çok yüksekliği (tasarım pikseli); fazlası kaydırılır
var weather_buttons := {}       # id -> Button
var daytime_buttons := {}
var difficulty_buttons := {}
var difficulty_info: Label
var preview: PanelContainer     # AircraftPreview
var aircraft_picker: OptionButton
var hangar_button: Button
var aircraft_info_button: Button
var hull_bar: VBoxContainer
var no_aircraft: VBoxContainer  # hazır uçak yoksa görünür
var equipment_list: VBoxContainer
var munition_rows := {}         # mühimmat_id -> {count, minus, plus, fill, info}
var capacity_bar: VBoxContainer
var cost_value: Label
var credits_value: Label
var validation_label: Label
var summary_label: Label
var start_reason_label: Label
var back_button: Button
var start_button: Button
var step_labels := {}           # adım -> Label
var toast: PanelContainer
var maps: Node
var thumbnails: Node

var _info_card: AcceptDialog
var _ready_aircraft: Array = []
var _slots := 0
var _equipment: Array = []
var _starting := false


func _ready() -> void:
	WindowControls.ensure(get_tree())
	theme = UiThemeV2.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if catalog == null:
		catalog = CatalogLoader.new()
		if not catalog.load_all():
			_show_errors(catalog.errors)
			return
	var locale_error := Texts.load_locale(catalog.language)
	if locale_error != "":
		_show_errors(PackedStringArray([locale_error]))
		return
	state = SaveService.load_or_create(catalog)["state"]
	_ready_aircraft = state.aircraft.filter(func(e): return int(e["repair_days"]) <= 0)
	_resolve_initial()
	var view: Dictionary = ViewSettings.read()
	_build(view)
	_info_card = InfoCard.new()
	add_child(_info_card)
	maps = MissionMaps.new()
	maps.rendered.connect(_on_map)
	add_child(maps)
	thumbnails = AircraftThumbnails.new()
	thumbnails.rendered.connect(func(type_id: String, texture: Texture2D): preview.set_thumbnail(type_id, texture))
	add_child(thumbnails)
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	set_mission(mission_id)
	set_aircraft(aircraft_uid)
	maps.render(catalog, catalog.get_all_missions().map(func(m): return str(m["id"])))
	var types: Array = []
	for entry in _ready_aircraft:
		if not types.has(entry["type_id"]):
			types.append(entry["type_id"])
	thumbnails.render(types, preview.model_scale)
	if notice != "":
		toast.show_message(notice, Toast.Kind.WARNING, 4.0)
	mission_picker.grab_focus.call_deferred()   # klavye odağı (UX-15); Enter görevi kendiliğinden başlatmaz


## Başlangıç seçimleri: geçersiz görev/zorlukta ayarlardaki başlangıç değeri; istenen uçak hazır değilse ilk hazır uçak.
func _open_missions() -> Array:
	return catalog.get_available_missions().filter(func(m): return catalog.mission_requirement(str(m["id"]), state.best_scores, state) == "")


func _resolve_initial() -> void:
	var start := str(catalog.settings["start_mission_id"])
	if catalog.get_mission(mission_id).is_empty() and not state.best_scores.has(start):
		mission_id = start
	# Yalnız oyuncuya sunulan ve kilidi açık görev hazırlanır (KURALLAR §78); değilse sıradaki açık görev.
	if not catalog.is_mission_open(mission_id, state.best_scores, state):
		var open: Array = _open_missions()
		if not open.is_empty():
			var pending: Array = open.filter(func(m): return not m.has("package_version") and not state.best_scores.has(str(m["id"])))
			mission_id = str((pending[0] if not pending.is_empty() else open[0])["id"])
	if catalog.get_difficulty(difficulty_id).is_empty():
		difficulty_id = str(catalog.settings["start_difficulty_id"])
	weather_id = str(catalog.settings.get("briefing_weather_id", catalog.settings["start_weather_id"]))
	var requested := aircraft_uid
	if not _ready_aircraft.any(func(e): return e["uid"] == requested):
		aircraft_uid = str(_ready_aircraft[0]["uid"]) if not _ready_aircraft.is_empty() else ""
		if requested != "" and aircraft_uid != "":
			notice = Texts.t("briefing.not_ready")


# --- Kuruluş -----------------------------------------------------------------------------------------------------

func _build(view: Dictionary) -> void:
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title(Texts.t("cc.caption"), Texts.t("briefing.title"))
	shell.show_back(Texts.t("briefing.back"))
	shell.set_nav_visible(false)
	shell.back_requested.connect(_go_back)
	_build_steps()
	shell.set_status("credits", Texts.t("cc.credits"), UiFormat.group_digits(state.credits), UiTokens.WARNING)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	shell.content.add_child(columns)
	_build_mission_column(columns)
	_build_aircraft_column(columns, view)
	_build_equipment_column(columns)
	_build_action_bar()
	toast = Toast.new()
	add_child(toast)


func _build_steps() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	shell.top_actions.add_child(row)
	for id in STEPS:
		var label := Label.new()
		label.theme_type_variation = "KitCaption"
		label.text = Texts.t("briefing.step_" + id)
		row.add_child(label)
		step_labels[id] = label


func _column(parent: Control, ratio: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	panel.add_child(column)
	return column


func _caption(parent: Control, key: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = "KitCaption"
	label.text = Texts.t(key)
	parent.add_child(label)
	return label


## Sol: görev ve ortam (uzun içerik kaydırılır).
func _build_mission_column(parent: Control) -> void:
	var outer := _column(parent, 2.7)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	outer.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	scroll.add_child(column)
	_caption(column, "briefing.mission")
	mission_picker = OptionButton.new()
	mission_picker.clip_text = true
	for mission in _open_missions():
		mission_picker.add_item(str(mission["display_name"]))
		mission_picker.set_item_metadata(mission_picker.item_count - 1, str(mission["id"]))
	mission_picker.item_selected.connect(func(index: int): set_mission(str(mission_picker.get_item_metadata(index))))
	column.add_child(mission_picker)
	var frame := PanelContainer.new()
	frame.clip_contents = true
	var box := StyleBoxFlat.new()
	box.bg_color = UiTokens.BG_BASE
	box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS))
	frame.add_theme_stylebox_override("panel", box)
	frame.resized.connect(func(): frame.custom_minimum_size.y = roundf(frame.size.x * 9.0 / 16.0))
	column.add_child(frame)
	mission_preview = TextureRect.new()
	mission_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mission_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(mission_preview)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(chips)
	grade_chip = StatusChip.make(StatusChip.Kind.NEUTRAL, "", "stats")
	chips.add_child(grade_chip)
	objective_chip = StatusChip.make(StatusChip.Kind.INFO, "", "mission")
	chips.add_child(objective_chip)
	description_label = Label.new()
	description_label.theme_type_variation = "KitMuted"
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Uzun açıklama (Girit Harekâtı) hava, gün saati ve zorluk seçimini ekranın altına itmesin: açıklama kendi
	# kısa kaydırma alanında durur, seçimler 720p'de de görünür kalır.
	_description_scroll = ScrollContainer.new()
	_description_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_description_scroll.add_child(description_label)
	column.add_child(_description_scroll)

	_caption(column, "briefing.weather")
	var weather_ids: Array = [MissionConditions.RANDOM]
	var weather_names: Array = [Texts.t("weather.random")]
	for weather in catalog.get_all_weather():
		weather_ids.append(str(weather["id"]))
		weather_names.append(str(weather["display_name"]))
	_choices(column, weather_ids, weather_names, weather_id, weather_buttons, func(id: String):
		weather_id = id
		_refresh())
	_caption(column, "briefing.daytime")
	var daytime: Dictionary = ViewSettings.read().get("daytime", {})
	daytime_id = Daytime.current_id(daytime) if not daytime.is_empty() else ""
	var daytime_ids: Array = (daytime.get("levels", []) as Array).map(func(l): return str(l["id"]))
	if not daytime_ids.is_empty():
		daytime_ids.push_front(Daytime.RANDOM)
	_choices(column, daytime_ids, daytime_ids.map(func(id): return Texts.t("daytime." + id)), daytime_id, daytime_buttons,
		func(id: String):
			daytime_id = id
			OptionsService.save_daytime(id)
			_refresh())
	_caption(column, "briefing.difficulty")
	var levels: Array = catalog.get_all_difficulties()
	_choices(column, levels.map(func(l): return str(l["id"])), levels.map(func(l): return str(l["display_name"])),
		difficulty_id, difficulty_buttons, func(id: String):
			difficulty_id = id
			_refresh())
	difficulty_info = Label.new()
	difficulty_info.theme_type_variation = "KitCaption"
	difficulty_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(difficulty_info)


## Seçim grubu: açılır liste yerine yan yana ikincil düğmeler; seçili olan vurgulu.
func _choices(parent: Control, ids: Array, labels: Array, selected: String, buttons: Dictionary, on_pick: Callable) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_XS))
	flow.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_XS))
	parent.add_child(flow)
	var group := ButtonGroup.new()
	for i in ids.size():
		var button := Button.new()
		button.theme_type_variation = "KitSecondary"
		button.toggle_mode = true
		button.button_group = group
		button.text = str(labels[i])
		button.custom_minimum_size = Vector2(UiTokens.px(96), UiTokens.px(40))
		button.set_pressed_no_signal(ids[i] == selected)
		button.pressed.connect(on_pick.bind(str(ids[i])))
		flow.add_child(button)
		buttons[ids[i]] = button


## Orta: uçak önizlemesi, filodan hazır uçak seçimi ve gövde.
func _build_aircraft_column(parent: Control, view: Dictionary) -> void:
	var column := _column(parent, 4.0)
	preview = AircraftPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(preview)
	preview.build(view, Texts.t("hangar_v2.hint"))
	no_aircraft = EmptyState.new()
	no_aircraft.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(no_aircraft)
	no_aircraft.setup(Texts.t("briefing.no_aircraft_title"), Texts.t("briefing.no_aircraft"), "aircraft",
		Texts.t("briefing.no_aircraft_action"))
	no_aircraft.action.connect(func(): SceneFlow.go_to_hangar(get_tree(), catalog, "", "maintenance"))
	_caption(column, "briefing.aircraft")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(row)
	aircraft_picker = OptionButton.new()
	aircraft_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aircraft_picker.clip_text = true
	for entry in _ready_aircraft:
		var type: Dictionary = catalog.get_aircraft(str(entry["type_id"]))
		aircraft_picker.add_item(Texts.t("briefing.aircraft_option", [entry["name"], type.get("display_name", entry["type_id"])]))
		aircraft_picker.set_item_metadata(aircraft_picker.item_count - 1, str(entry["uid"]))
	aircraft_picker.item_selected.connect(func(index: int): set_aircraft(str(aircraft_picker.get_item_metadata(index))))
	row.add_child(aircraft_picker)
	aircraft_info_button = ActionButton.make(Texts.t("briefing.aircraft_info"), ActionButton.Kind.SECONDARY, "info")
	aircraft_info_button.activated.connect(_on_aircraft_info)
	row.add_child(aircraft_info_button)
	hangar_button = ActionButton.make(Texts.t("briefing.to_hangar"), ActionButton.Kind.SECONDARY, "hangar")
	hangar_button.activated.connect(func(): SceneFlow.go_to_hangar(get_tree(), catalog, aircraft_uid))
	row.add_child(hangar_button)
	hull_bar = StatBar.new()
	hull_bar.setup(Texts.t("briefing.hull"))
	column.add_child(hull_bar)


## Sağ: ekipman kartları, kapasite, bedel ve doğrulama.
func _build_equipment_column(parent: Control) -> void:
	var column := _column(parent, 3.3)
	_caption(column, "briefing.equipment")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	equipment_list = VBoxContainer.new()
	equipment_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equipment_list.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	scroll.add_child(equipment_list)
	capacity_bar = StatBar.new()
	capacity_bar.setup(Texts.t("briefing.capacity"), true)
	column.add_child(capacity_bar)
	var facts := GridContainer.new()
	facts.columns = 2
	facts.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_L))
	column.add_child(facts)
	for pair in [["briefing.cost", "cost"], ["briefing.credits", "credits"]]:
		var key := Label.new()
		key.theme_type_variation = "KitMuted"
		key.text = Texts.t(pair[0])
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		facts.add_child(key)
		var value := Label.new()
		value.theme_type_variation = "KitBody"
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		facts.add_child(value)
		if pair[1] == "cost":
			cost_value = value
		else:
			credits_value = value
	validation_label = Label.new()
	validation_label.theme_type_variation = "KitMuted"
	validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(validation_label)


func _build_action_bar() -> void:
	shell.set_action_bar_visible(true)
	back_button = ActionButton.make(Texts.t("briefing.back"), ActionButton.Kind.SECONDARY, "back")
	back_button.activated.connect(_go_back)
	shell.action_left.add_child(back_button)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 0)
	shell.action_center.add_child(middle)
	summary_label = Label.new()
	summary_label.theme_type_variation = "KitMuted"
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	middle.add_child(summary_label)
	start_reason_label = Label.new()   # başlatma engeli düğmenin yanında da yazılır
	start_reason_label.theme_type_variation = "KitCaption"
	start_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_reason_label.add_theme_color_override("font_color", UiTokens.WARNING)
	middle.add_child(start_reason_label)
	start_button = ActionButton.make(Texts.t("briefing.start"), ActionButton.Kind.PRIMARY, "play")
	start_button.custom_minimum_size.x = UiTokens.px(300)
	start_button.activated.connect(_on_start)
	shell.action_right.add_child(start_button)


## Ekipman kartı: ad, yuva ve depodaki adet (KURALLAR §72); − adet +, Doldur ve Bilgi.
func _add_munition_card(munition_id: String) -> void:
	var munition: Dictionary = catalog.get_munition(munition_id)
	var stats: Dictionary = munition["game_stats"]
	var card := PanelContainer.new()
	card.theme_type_variation = "KitSurface2"
	equipment_list.add_child(card)
	# Üç satırlık kart 720p'de yedi kart sığsın diye dikey iç boşluk daraltılır (BİLGİ-1d).
	var box := card.get_theme_stylebox("panel").duplicate() as StyleBox
	box.content_margin_top = UiTokens.px(UiTokens.SPACE_XS)
	box.content_margin_bottom = UiTokens.px(UiTokens.SPACE_XS)
	card.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	card.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var name_label := Label.new()
	name_label.theme_type_variation = "KitBody"
	name_label.text = str(munition["display_name"])
	texts.add_child(name_label)
	var caption := Label.new()
	caption.theme_type_variation = "KitCaption"
	caption.text = _munition_caption(munition_id, 0)
	texts.add_child(caption)
	# İkinci satır: seçimi belirleyen oyun değerleri (hasar, menzil, güdüm); ipucu güdümü açıklar.
	var facts := Label.new()
	facts.theme_type_variation = "KitCaption"
	# Gerçek ölçekli haritada (KURALLAR §117) menzil kilometre olarak gösterilir.
	var unit_m := float(catalog.get_map(str(catalog.get_mission(mission_id).get("map_id", ""))).get("unit_m", 0.0))
	var reference: Dictionary = preload("res://scripts/view3d/view_settings.gd").read().get("range_scale", {})
	var reach := UiFormat.group_digits(int(stats["range"]))
	if unit_m > 0.0 and not reference.is_empty():
		reach = Texts.t("briefing.range_km", [RealRange.km(RealRange.units(float(stats["range"]), unit_m, reference), unit_m, reference)])
	# Bırakma zarfı (§122): menzil irtifaya bağlıdır; kartta seçili uçağın alçak–yüksek erişimi yazar.
	var tiers := _tier_reaches(munition, unit_m, reference)
	if not tiers.is_empty():
		reach = Texts.t("briefing.range_km_span", [_km_text(tiers["low"]), _km_text(tiers["high"])])
	facts.text = Texts.t("briefing.munition_facts", [int(stats["damage"]), reach,
		Texts.t("briefing.guidance_" + str(stats["guidance"]))])
	facts.tooltip_text = Texts.t("logistics.m_guidance") + ": " + Texts.t("logistics.m_guidance_" + str(stats["guidance"]))
	if int(stats["min_range"]) > 0:
		facts.tooltip_text += "\n" + Texts.t("briefing.min_range_tip", [UiFormat.reference_distance(float(stats["min_range"]))])
	if not tiers.is_empty():
		facts.tooltip_text += "\n" + Texts.t("briefing.range_tiers_tip", [UiFormat.group_digits(int(tiers["low_m"])),
			_km_text(tiers["low"]), UiFormat.group_digits(int(tiers["high_m"])), _km_text(tiers["high"])])
	facts.mouse_filter = Control.MOUSE_FILTER_STOP
	texts.add_child(facts)
	# Adet düğmeleri `pressed` kullanır: art arda tıklama kilitlenmez (her tıklama bir adet).
	var minus := ActionButton.make("", ActionButton.Kind.ICON, "minus")
	minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minus.pressed.connect(change_count.bind(munition_id, -1))
	row.add_child(minus)
	var count := Label.new()
	count.theme_type_variation = "KitBody"
	count.custom_minimum_size = Vector2(UiTokens.px(36), 0)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(count)
	var plus := ActionButton.make("", ActionButton.Kind.ICON, "plus")
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.pressed.connect(change_count.bind(munition_id, 1))
	row.add_child(plus)
	var fill := Button.new()
	fill.theme_type_variation = "KitSecondary"
	fill.text = Texts.t("prep.fill")
	fill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fill.pressed.connect(fill_with.bind(munition_id))
	row.add_child(fill)
	var info := ActionButton.make("", ActionButton.Kind.ICON, "info")
	info.tooltip_text = Texts.t("info_card.button")
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.activated.connect(func(): _info_card.show_munition(munition))
	row.add_child(info)
	munition_rows[munition_id] = {"count": count, "minus": minus, "plus": plus, "fill": fill, "info": info, "card": card, "caption": caption, "facts": facts}


# --- Seçimler ----------------------------------------------------------------------------------------------------

func set_mission(id: String) -> void:
	if catalog.get_mission(id).is_empty():
		return
	mission_id = id
	for i in mission_picker.item_count:
		if mission_picker.get_item_metadata(i) == id:
			mission_picker.select(i)
	var mission: Dictionary = catalog.get_mission(id)
	var grade := str(mission.get("grade", ""))
	grade_chip.visible = GRADE_KINDS.has(grade)
	if grade_chip.visible:
		grade_chip.setup(GRADE_KINDS[grade], Texts.t("mission_center.grade_" + grade), "stats")
	objective_chip.setup(StatusChip.Kind.INFO, Texts.t("mission_center.group_free_flight" if mission.get("free_flight", false) else "route.route" if mission.has("route") else "mission_center.objective_" + str(mission["objective"])), "mission")
	description_label.text = str(mission["description"])
	_fit_description.call_deferred()
	mission_preview.texture = MissionMaps.preview(id, catalog)
	_refresh()


## Uçak değişince ekipman kartları yeni tipe göre kurulur; taslak yükleme yeni kurallara göre yeniden
## doğrulanır (uyumsuz veya sığmayan adetler çıkarılır, oyuncuya bildirilir).
func set_aircraft(uid: String) -> void:
	var entry: Dictionary = state.get_aircraft(uid) if uid != "" else {}
	aircraft_uid = uid if not entry.is_empty() else ""
	for child in equipment_list.get_children():
		equipment_list.remove_child(child)
		child.queue_free()
	munition_rows.clear()
	var has := not entry.is_empty()
	preview.visible = has
	no_aircraft.visible = not has
	for node in [aircraft_picker, aircraft_info_button, hull_bar]:
		node.visible = has
	if not has:
		_slots = 0
		_equipment = []
		loadout = {}
		preview.show_aircraft("", "", "")
		_refresh()
		return
	for i in aircraft_picker.item_count:
		if aircraft_picker.get_item_metadata(i) == uid:
			aircraft_picker.select(i)
	var type: Dictionary = catalog.get_aircraft(str(entry["type_id"]))
	_slots = int(type["game_stats"]["equipment_slots"])
	_equipment = type["equipment_ids"]
	for munition_id in _equipment:
		_add_munition_card(str(munition_id))
	var previous := loadout
	loadout = {}
	var dropped := false
	for munition_id in previous:
		for i in int(previous[munition_id]):
			if can_add(str(munition_id)):
				loadout[munition_id] = int(loadout.get(munition_id, 0)) + 1
			else:
				dropped = true
	if dropped:
		toast.show_message(Texts.t("briefing.loadout_adjusted"), Toast.Kind.WARNING, 4.0)
	var max_hp := int(type["game_stats"].get("hp", 0))
	hull_bar.set_values(int(entry["hp"]), max_hp)
	preview.show_aircraft(uid, str(entry["type_id"]), str(entry["name"]),
		"%s · %s" % [type.get("display_name", entry["type_id"]), Texts.t("briefing.slots", [_slots])])
	_refresh()


func change_count(munition_id: String, delta: int) -> void:
	var current := int(loadout.get(munition_id, 0))
	if delta > 0 and not can_add(munition_id):
		return
	if delta < 0 and current == 0:
		return
	loadout[munition_id] = current + delta
	if loadout[munition_id] == 0:
		loadout.erase(munition_id)
	_refresh()


## Kalan kapasiteyi bu mühimmatla doldurur (mevcut Doldur kuralı).
func fill_with(munition_id: String) -> void:
	while can_add(munition_id):
		loadout[munition_id] = int(loadout.get(munition_id, 0)) + 1
	_refresh()


## Yuva ve depo sınırı (KURALLAR §72).
func can_add(munition_id: String) -> bool:
	return add_block_reason(munition_id) == ""


## Bir adet daha eklenemiyorsa nedeni; eklenebiliyorsa boş.
## "2 yuva · depoda 22": depoda kalan = stok − bu yüklemeye alınan.
## Gerçek ölçekli haritada seçili uçağın Alçak ve Yüksek kademesinden deniz seviyesindeki hedefe erişim (km);
## bırakma zarfı geçerli değilse boş.
func _tier_reaches(munition: Dictionary, unit_m: float, reference: Dictionary) -> Dictionary:
	var view: Dictionary = ViewSettings.read()
	var entry: Dictionary = state.get_aircraft(aircraft_uid) if aircraft_uid != "" else {}
	if unit_m <= 0.0 or reference.is_empty() or entry.is_empty() or not view.has("release") or not munition.has("flight"):
		return {}
	var max_km := RealRange.km(RealRange.units(float(munition["game_stats"]["range"]), unit_m, reference), unit_m, reference)
	var low_m := float(view["altitudes"][int(view["start_altitude"])]["meters"])
	var high_m := float(catalog.get_aircraft(str(entry["type_id"]))["altitude"]["ceiling_m"])
	return {"low_m": low_m, "high_m": high_m,
		"low": ReleaseEnvelope.reach_km(max_km, munition["flight"], low_m, view["release"]),
		"high": ReleaseEnvelope.reach_km(max_km, munition["flight"], high_m, view["release"])}


## 10 km altında bir ondalık, üstünde tam sayı.
static func _km_text(km: float) -> String:
	return String.num(km, 1 if km < 10.0 else 0)


func _munition_caption(munition_id: String, count: int) -> String:
	return Texts.t("briefing.munition_caption", [int(catalog.get_munition(munition_id)["game_stats"]["capacity_cost"]),
		Texts.t("briefing.in_depot", [state.get_stock(munition_id) - count])])


func add_block_reason(munition_id: String) -> String:
	if aircraft_uid == "" or not _equipment.has(munition_id):
		return Texts.t("briefing.full")
	if not LoadoutRules.can_add(loadout, munition_id, catalog, _slots):
		return Texts.t("briefing.full")
	if not LoadoutRules.can_add_from_stock(loadout, munition_id, state.munitions):
		return Texts.t("briefing.no_stock")
	return ""


func _is_recon() -> bool:
	return str(catalog.get_mission(mission_id).get("objective", "")) == "recon"


## Başlatmayı engelleyen neden; boşsa görev başlatılabilir.
func start_block_reason() -> String:
	if SuspendedMission.block_reason() != "":   # askıda görev varken yeni görev başlamaz (SAVE-02)
		return SuspendedMission.block_reason()
	if aircraft_uid == "":
		return Texts.t("briefing.blocked_no_aircraft")
	if LoadoutRules.count(loadout) == 0 and not _is_recon():
		return Texts.t("prep.unarmed_aircraft" if _equipment.is_empty() else "prep.need_one")
	return ""


func _refresh() -> void:
	for munition_id in munition_rows:
		var row: Dictionary = munition_rows[munition_id]
		var count := int(loadout.get(munition_id, 0))
		row["count"].text = str(count)
		row["minus"].disabled = count == 0
		var reason := add_block_reason(munition_id)
		row["plus"].set_blocked(reason)
		row["fill"].disabled = reason != ""
		row["fill"].tooltip_text = reason
		# Depoda kalan = stok − bu yüklemeye alınan
		row["caption"].text = _munition_caption(munition_id, count)
	# Önizlemede kanat altı seçilen yüklemeyi gösterir (görevdeki dizilişle aynı: büyükler içte).
	preview.show_loadout(loadout, catalog.get_all_munitions().map(func(m): return str(m["id"])))
	capacity_bar.set_values(LoadoutRules.total_cost(loadout, catalog), _slots)
	cost_value.text = Texts.t("briefing.cost_value", [UiFormat.group_digits(LoadoutRules.credit_cost(loadout, catalog))])
	credits_value.text = UiFormat.group_digits(state.credits)
	var reason := start_block_reason()
	start_button.set_blocked(reason)
	start_reason_label.text = reason
	start_reason_label.visible = reason != ""
	var empty := LoadoutRules.count(loadout) == 0
	validation_label.text = reason if reason != "" else (Texts.t("prep.recon_no_ammo") if empty and _is_recon() else "")
	if reason == "" and int(loadout.get("somj", 0)) > 0:
		var entry: Dictionary = state.get_aircraft(aircraft_uid)
		validation_label.text = UiFormat.somj_location(catalog.get_aircraft(str(entry["type_id"])), loadout)
	validation_label.add_theme_color_override("font_color", UiTokens.WARNING if reason != "" else UiTokens.INFO)
	_show_difficulty_info()
	_update_steps()
	_update_summary()


func _show_difficulty_info() -> void:
	var mission: Dictionary = catalog.get_mission(mission_id)
	if mission.get("free_flight", false):
		difficulty_info.text = ""
		return
	var goal := DifficultyRules.bonus_goal(mission, difficulty_id)
	if not goal.is_empty():
		if state.best_scores.has(mission_id):
			difficulty_info.text = Texts.t("prep.bonus_replay")
			return
		var conditions := PackedStringArray()
		if goal.has("energy"):
			conditions.append(Texts.t("prep.bonus_energy", [int(goal["energy"])]))
		if goal.has("minutes"):
			conditions.append(Texts.t("prep.bonus_time", [int(goal["minutes"])]))
		difficulty_info.text = Texts.t("prep.bonus", [int(goal["credits"]), " · ".join(conditions)])
		return
	if not DifficultyRules.mission_has_defense(mission):
		difficulty_info.text = Texts.t("route.optional" if mission.has("route") else "prep.difficulty_none")
		return
	var difficulty: Dictionary = catalog.get_difficulty(difficulty_id)
	difficulty_info.text = Texts.t("prep.difficulty_info", [int(difficulty["hit_chance_modifier"]),
		String.num(float(difficulty["fire_interval_multiplier"]), 2),
		String.num(DifficultyRules.reward_multiplier(catalog, mission_id, difficulty_id), 2)])


## Adım göstergesi yalnız bilgi verir: tamamlanan adım vurgu renginde.
func _update_steps() -> void:
	var done := {
		"mission": true,
		"aircraft": aircraft_uid != "",
		"equipment": aircraft_uid != "" and (LoadoutRules.count(loadout) > 0 or _is_recon()),
		"confirm": start_block_reason() == "",
	}
	for id in STEPS:
		step_labels[id].add_theme_color_override("font_color", UiTokens.ACCENT if done[id] else UiTokens.TEXT_MUTED)


func _update_summary() -> void:
	var entry: Dictionary = state.get_aircraft(aircraft_uid) if aircraft_uid != "" else {}
	var weather: Dictionary = {}
	for item in catalog.get_all_weather():
		if item["id"] == weather_id:
			weather = item
	summary_label.text = Texts.t("briefing.summary", [str(catalog.get_mission(mission_id)["display_name"]),
		str(entry.get("name", "—")), LoadoutRules.count(loadout),
		Texts.t("weather.random") if weather_id == MissionConditions.RANDOM else str(weather.get("display_name", weather_id)),
		Texts.t("daytime." + daytime_id) if daytime_id != "" else "—",
		str(catalog.get_difficulty(difficulty_id).get("display_name", difficulty_id))])


func _on_map(id: String, texture: Texture2D) -> void:
	if id == mission_id:
		mission_preview.texture = texture


func _on_aircraft_info() -> void:
	var entry: Dictionary = state.get_aircraft(aircraft_uid)
	if not entry.is_empty():
		_info_card.show_aircraft(catalog.get_aircraft(str(entry["type_id"])))


# --- Eylemler ----------------------------------------------------------------------------------------------------

## Mevcut başlatma akışı: SceneFlow.start_mission. Başlatma sırasında tekrar komutu engellenir.
func _on_start() -> void:
	if _starting or start_block_reason() != "":
		return
	_starting = true
	SceneFlow.start_mission(get_tree(), catalog, loadout, weather_id, mission_id, aircraft_uid, difficulty_id)


## Geri: geldiği ekrana döner, seçimi korur (Görev Merkezi'nde görev, Hangar'da uçak seçili açılır).
func _go_back() -> void:
	match origin:
		"missions":
			SceneFlow.go_to_mission_center(get_tree(), catalog, mission_id)
		"hangar":
			SceneFlow.go_to_hangar(get_tree(), catalog, aircraft_uid)
		_:
			SceneFlow.go_to_base(get_tree(), catalog)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _info_card.visible:
		get_viewport().set_input_as_handled()
		_go_back()


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup(ErrorOverlay.data_title(), messages)
	add_child(overlay)


## Açıklama alanı metne göre büyür, `DESCRIPTION_MAX_HEIGHT` üstünde kaydırılır.
func _fit_description() -> void:
	if _description_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame   # sarmalı metnin yüksekliği yerleşimden sonra bilinir
	if is_instance_valid(_description_scroll):
		_description_scroll.custom_minimum_size.y = minf(description_label.get_minimum_size().y + UiTokens.px(8.0), UiTokens.px(DESCRIPTION_MAX_HEIGHT))
