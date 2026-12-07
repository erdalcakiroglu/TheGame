extends Control
## Hangar (UI/UX v2.0 §19, UI-04): solda seçili uçağın 3D önizlemesi (sürükle: döndür, tekerlek: yakınlaştır),
## sağda ayrıntılar ve tek birincil eylem "Göreve Hazırla", altta filtrelenebilir filo kartları.
## Kaydı yalnız okur; seçim kalıcı durumu değiştirmez. Bakımdaki uçak göreve gönderilemez (gerekçe gösterilir).
## Görev hazırlığı mevcut akışla açılır: SceneFlow.go_to_preparation(uçak kimliği).

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const InfoCard := preload("res://scripts/ui/info_card.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const Quality := preload("res://scripts/view3d/quality.gd")
const AircraftStage := preload("res://scripts/view3d/aircraft_stage.gd")
const AircraftThumbnails := preload("res://scripts/view3d/aircraft_thumbnails.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const SelectableCard := preload("res://scripts/ui/kit/components/selectable_card.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")
const EmptyState := preload("res://scripts/ui/kit/components/empty_state.gd")

const FILTERS := ["all", "ready", "maintenance"]

## SceneFlow verir: katalog, başta seçili uçak ve filtre.
var catalog: RefCounted = null
var aircraft_uid := ""
var filter_id := "all"

var state: RefCounted
var shell: Control
var stage: Node3D               # 3D önizleme; Düşük kalitede null
var cards := {}                 # uid -> SelectableCard (görünür filtrede)
var filter_buttons := {}        # filtre -> Button
var prepare_button: Button
var info_button: Button
var name_label: Label
var type_label: Label
var status_chip: PanelContainer
var hull_bar: VBoxContainer
var stats_grid: GridContainer
var reason_label: Label
var preview_title: Label
var card_row: HBoxContainer
var thumbnails: Node

var _info_card: AcceptDialog
var _model_scale := 1.0
var _preview_holder: Control
var _fallback: TextureRect
var _dragging := false


func _ready() -> void:
	WindowControls.ensure(get_tree())
	theme = UiThemeV2.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	var view: Dictionary = ViewSettings.read()
	_model_scale = float(view.get("model_scale", 1.0))
	if not FILTERS.has(filter_id):
		filter_id = "all"
	_build(view)
	_info_card = InfoCard.new()
	add_child(_info_card)
	thumbnails = AircraftThumbnails.new()
	thumbnails.rendered.connect(_on_thumbnail)
	add_child(thumbnails)
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	_fill_cards()
	var types: Array = []
	for entry in state.aircraft:
		if not types.has(entry["type_id"]):
			types.append(entry["type_id"])
	thumbnails.render(types, _model_scale)


# --- Kuruluş -----------------------------------------------------------------------------------------------------

func _build(view: Dictionary) -> void:
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title(Texts.t("cc.caption"), Texts.t("hangar_v2.title"))
	shell.show_back(Texts.t("cc.back_to_cc"))
	shell.set_nav_visible(false)   # önizlemeye yer: hangar komuta merkezinin alt ekranıdır
	shell.back_requested.connect(_go_back)
	var limit := int(catalog.settings["fleet_settings"]["max_aircraft"])
	shell.set_status("fleet", Texts.t("cc.fleet"), "%d/%d" % [state.aircraft.size(), limit])
	shell.set_status("credits", Texts.t("cc.credits"), UiFormat.group_digits(state.credits), UiTokens.WARNING)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	shell.content.add_child(column)
	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	column.add_child(top)
	_build_preview(top, view)
	_build_details(top)
	_build_strip(column)


func _build_preview(parent: Control, view: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 2.0
	panel.clip_contents = true
	var box := StyleBoxFlat.new()   # önizleme kenara kadar uzanır
	box.bg_color = UiTokens.BG_BASE
	box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS))
	panel.add_theme_stylebox_override("panel", box)
	parent.add_child(panel)
	_preview_holder = panel
	_fallback = TextureRect.new()
	_fallback.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fallback.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel.add_child(_fallback)
	var level := _quality_level(view)
	if not level.is_empty():
		var container := SubViewportContainer.new()
		container.stretch = true
		container.mouse_filter = Control.MOUSE_FILTER_STOP
		container.gui_input.connect(_on_preview_input)
		panel.add_child(container)
		var viewport := SubViewport.new()
		viewport.own_world_3d = true
		viewport.scaling_3d_scale = float(level["render_scale"])
		viewport.msaa_3d = Viewport.MSAA_4X if level["id"] == "high" else Viewport.MSAA_2X
		container.add_child(viewport)
		stage = AircraftStage.new()
		viewport.add_child(stage)
		stage.build(bool(level["glow"]), bool(level["shadows"]))
	var overlay := MarginContainer.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		overlay.add_theme_constant_override("margin_" + side, UiTokens.px(UiTokens.SPACE_L))
	panel.add_child(overlay)
	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(labels)
	preview_title = Label.new()
	preview_title.theme_type_variation = "KitScreenTitle"
	labels.add_child(preview_title)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.add_child(filler)
	var hint := Label.new()
	hint.theme_type_variation = "KitCaption"
	hint.text = Texts.t("hangar_v2.hint") if stage != null else Texts.t("hangar_v2.no_preview")
	labels.add_child(hint)


## Kayıtlı kalite kademesi; Düşük ise boş (3D önizleme kurulmaz, kart görseli büyütülerek gösterilir).
func _quality_level(view: Dictionary) -> Dictionary:
	var quality: Dictionary = view.get("quality", {})
	if quality.is_empty():
		return {}
	var id := Quality.current_id(quality)
	for item in quality["levels"]:
		if item["id"] == id and id != "low":
			return item
	return {}


func _build_details(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(UiTokens.px(420), 0)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	panel.add_child(column)
	name_label = Label.new()
	name_label.theme_type_variation = "KitScreenTitle"
	column.add_child(name_label)
	type_label = Label.new()
	type_label.theme_type_variation = "KitMuted"
	column.add_child(type_label)
	status_chip = StatusChip.make(StatusChip.Kind.READY, "")
	column.add_child(status_chip)
	hull_bar = StatBar.new()
	hull_bar.setup(Texts.t("hangar_v2.hull"))
	column.add_child(hull_bar)
	var caption := Label.new()
	caption.theme_type_variation = "KitCaption"
	caption.text = Texts.t("hangar_v2.stats")
	column.add_child(caption)
	stats_grid = GridContainer.new()
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_XL))
	stats_grid.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_XS))
	column.add_child(stats_grid)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(filler)
	reason_label = Label.new()
	reason_label.theme_type_variation = "KitMuted"
	reason_label.add_theme_color_override("font_color", UiTokens.WARNING)
	reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(reason_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(actions)
	info_button = ActionButton.make(Texts.t("hangar_v2.info"), ActionButton.Kind.SECONDARY, "info")
	info_button.activated.connect(_on_info)
	actions.add_child(info_button)
	prepare_button = ActionButton.make(Texts.t("hangar_v2.prepare"), ActionButton.Kind.PRIMARY, "play")
	prepare_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prepare_button.activated.connect(_on_prepare)
	actions.add_child(prepare_button)


func _build_strip(parent: Control) -> void:
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	parent.add_child(filters)
	var group := ButtonGroup.new()
	for id in FILTERS:
		var button := Button.new()
		button.theme_type_variation = "KitSecondary"
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(UiTokens.px(150), UiTokens.px(40))
		button.set_pressed_no_signal(id == filter_id)
		button.pressed.connect(set_filter.bind(id))
		filters.add_child(button)
		filter_buttons[id] = button
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(0, UiTokens.px(250))
	parent.add_child(scroll)
	card_row = HBoxContainer.new()
	card_row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	scroll.add_child(card_row)


# --- Liste ve seçim ----------------------------------------------------------------------------------------------

func _matches(entry: Dictionary, id: String) -> bool:
	var repairing := int(entry["repair_days"]) > 0
	return id == "all" or (id == "ready" and not repairing) or (id == "maintenance" and repairing)


func set_filter(id: String) -> void:
	filter_id = id
	if filter_buttons.has(id):
		filter_buttons[id].set_pressed_no_signal(true)
	_fill_cards()


## Kartlar filtreye göre (kayıttaki sırayla) yeniden kurulur; seçili uçak filtrede yoksa ilk uygun seçilir.
func _fill_cards() -> void:
	for id in FILTERS:
		var count: int = state.aircraft.filter(func(e): return _matches(e, id)).size()
		filter_buttons[id].text = Texts.t("hangar_v2.filter_" + id, [count])
	for child in card_row.get_children():
		card_row.remove_child(child)
		child.queue_free()
	cards.clear()
	var shown: Array = state.aircraft.filter(func(e): return _matches(e, filter_id))
	if state.aircraft.is_empty():
		_empty("hangar_v2.no_fleet_title", "hangar_v2.no_fleet", "")
	elif shown.is_empty():
		_empty("hangar_v2.empty_title", "hangar_v2.empty_message", "hangar_v2.empty_action")
	for entry in shown:
		var type: Dictionary = catalog.get_aircraft(str(entry["type_id"]))
		var card: PanelContainer = SelectableCard.new()
		card.custom_minimum_size = Vector2(UiTokens.px(230), 0)
		card_row.add_child(card)
		card.setup(str(entry["name"]), str(type.get("display_name", entry["type_id"])),
			AircraftThumbnails.cache.get(entry["type_id"]), "aircraft", 100.0)
		var repair := int(entry["repair_days"])
		card.add_footer(StatusChip.make(StatusChip.Kind.MAINTENANCE if repair > 0 else StatusChip.Kind.READY,
			Texts.t("hangar_v2.card_repair", [repair]) if repair > 0 else Texts.t("hangar_v2.card_ready")))
		var uid := str(entry["uid"])
		card.set_meta("uid", uid)
		card.set_meta("type_id", str(entry["type_id"]))
		card.chosen.connect(select.bind(uid))
		card.focus_entered.connect(select.bind(uid))   # klavye oklarıyla gezinti seçer
		cards[uid] = card
	var keep := shown.any(func(e): return e["uid"] == aircraft_uid)
	if not keep:
		var first_ready: Array = shown.filter(func(e): return int(e["repair_days"]) <= 0)
		aircraft_uid = str((first_ready[0] if not first_ready.is_empty() else shown[0])["uid"]) if not shown.is_empty() else ""
	select(aircraft_uid)


func _empty(title_key: String, message_key: String, action_key: String) -> void:
	var empty: VBoxContainer = EmptyState.new()
	card_row.add_child(empty)
	empty.setup(Texts.t(title_key), Texts.t(message_key), "hangar", Texts.t(action_key) if action_key != "" else "")
	empty.action.connect(set_filter.bind("all"))


## Seçili uçağı gösterir: kart vurgusu, 3D model, ayrıntılar ve birincil eylemin durumu. Kayıt değişmez.
func select(uid: String) -> void:
	var previous := aircraft_uid
	aircraft_uid = uid
	for key in cards:
		cards[key].set_selected(key == uid)
	var entry: Dictionary = state.get_aircraft(uid) if uid != "" else {}
	var has := not entry.is_empty()
	for node in [name_label, type_label, status_chip, hull_bar, stats_grid, info_button, prepare_button]:
		node.visible = has
	reason_label.text = ""
	preview_title.text = ""
	if not has:
		if stage != null:
			stage.show_aircraft("", "", _model_scale)
		_fallback.texture = null
		return
	var type: Dictionary = catalog.get_aircraft(str(entry["type_id"]))
	var stats: Dictionary = type.get("game_stats", {})
	var max_hp := int(stats.get("hp", 0))
	name_label.text = str(entry["name"])
	type_label.text = str(type.get("display_name", entry["type_id"]))
	preview_title.text = type_label.text
	var repair := int(entry["repair_days"])
	status_chip.setup(StatusChip.Kind.MAINTENANCE if repair > 0 else StatusChip.Kind.READY,
		Texts.t("hangar_v2.repair", [repair]) if repair > 0 else Texts.t("hangar_v2.ready"))
	hull_bar.fill_color = UiTokens.WARNING if repair > 0 else UiTokens.ACCENT   # bakımdaki gövde uyarı renginde
	hull_bar.set_values(int(entry["hp"]), max_hp)
	_fill_stats(type)
	var reason := Texts.t("hangar_v2.blocked_repair", [repair]) if repair > 0 else ""
	prepare_button.set_blocked(reason)
	reason_label.text = reason
	if stage != null and (previous != uid or stage.model == null):
		stage.show_aircraft(str(entry["type_id"]), str(entry["name"]), _model_scale)
	_fallback.texture = AircraftThumbnails.cache.get(entry["type_id"]) if stage == null else null


func _fill_stats(type: Dictionary) -> void:
	for child in stats_grid.get_children():
		stats_grid.remove_child(child)
		child.queue_free()
	var stats: Dictionary = type["game_stats"]
	var rows := [
		[Texts.t("hangar_v2.speed"), str(int(stats["move_speed"]))],
		[Texts.t("hangar_v2.endurance"), Texts.t("hangar_v2.endurance_value",
			[roundi(float(stats["energy"]) / float(stats["energy_per_second"]) / 60.0)])],
		[Texts.t("hangar_v2.slots"), str(int(stats["equipment_slots"]))],
		[Texts.t("hangar_v2.camera"), str(int(type["sensors"]["camera_range"]))],
	]
	if float(stats.get("radar_signature", 1.0)) < 1.0:
		rows.append([Texts.t("hangar_v2.signature"), Texts.t("hangar_v2.signature_value", [roundi(float(stats["radar_signature"]) * 100.0)])])
	for row in rows:
		var key := Label.new()
		key.theme_type_variation = "KitMuted"
		key.text = row[0]
		stats_grid.add_child(key)
		var value := Label.new()
		value.theme_type_variation = "KitBody"
		value.text = row[1]
		stats_grid.add_child(value)


func get_stat(label: String) -> String:
	for i in range(0, stats_grid.get_child_count() - 1, 2):
		if (stats_grid.get_child(i) as Label).text == label:
			return (stats_grid.get_child(i + 1) as Label).text
	return ""


func _on_thumbnail(type_id: String, texture: Texture2D) -> void:
	for card in cards.values():
		if card.get_meta("type_id") == type_id:
			card.set_thumbnail(texture)
	var entry: Dictionary = state.get_aircraft(aircraft_uid)
	if stage == null and not entry.is_empty() and entry["type_id"] == type_id:
		_fallback.texture = texture


# --- Eylemler ----------------------------------------------------------------------------------------------------

func _on_prepare() -> void:
	var entry: Dictionary = state.get_aircraft(aircraft_uid)
	if entry.is_empty() or int(entry["repair_days"]) > 0:   # bakımdaki uçak göreve gönderilemez
		return
	SceneFlow.go_to_preparation(get_tree(), catalog, "", aircraft_uid)


func _on_info() -> void:
	var entry: Dictionary = state.get_aircraft(aircraft_uid)
	if not entry.is_empty():
		_info_card.show_aircraft(catalog.get_aircraft(str(entry["type_id"])))


## Önizleme girişi: sürükleme döndürür, tekerlek yakınlaştırır; olay oyun kontrollerine geçmez.
func _on_preview_input(event: InputEvent) -> void:
	if stage == null:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
			stage.spinning = not button.pressed
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			stage.zoom_by(0.92)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			stage.zoom_by(1.08)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		stage.orbit((event as InputEventMouseMotion).relative)
		accept_event()


func _go_back() -> void:
	SceneFlow.go_to_base(get_tree(), catalog)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _info_card.visible:
		get_viewport().set_input_as_handled()
		_go_back()


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)
