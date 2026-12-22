extends Control
## Görev Merkezi (UI/UX v2.0 §22, UI-05): solda katalogdaki bütün görevler kart olarak (harita görseli,
## ad, harita · görev türü, derece, en iyi puan), sağda seçili görevin ayrıntısı ve tek birincil eylem
## "Göreve Hazırla". Görev seçmek kaydı değiştirmez ve oyunu başlatmaz; hazırlık ekranı görev seçili açılır.
## Kart görselleri oyunun kendi arazisinden çizilir (MissionMaps); görsel gelmeden de seçim yapılabilir.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const MissionMaps := preload("res://scripts/view3d/mission_maps.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const MainNav := preload("res://scripts/ui/kit/main_nav.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const SelectableCard := preload("res://scripts/ui/kit/components/selectable_card.gd")
const ConfirmDialog := preload("res://scripts/ui/kit/components/confirm_dialog.gd")
const OperationReset := preload("res://scripts/ui/operation_reset.gd")
const EmptyState := preload("res://scripts/ui/kit/components/empty_state.gd")

const CARD_WIDTH := 320.0      # 1080p referans: sütun sayısı bu genişliğe göre hesaplanır
const PREVIEW_MAX_HEIGHT := 440.0   # 1080p referans
const GRADE_KINDS := {"easy": StatusChip.Kind.SUCCESS, "medium": StatusChip.Kind.WARNING, "hard": StatusChip.Kind.FAILED}

## SceneFlow verir: katalog ve başta seçili görev.
var catalog: RefCounted = null
var mission_id := ""

var state: RefCounted
var shell: Control
var cards := {}                 # mission_id -> SelectableCard (katalog sırasıyla)
var card_grid: GridContainer
var section_grids: Dictionary = {}
var _sections: VBoxContainer
var preview: TextureRect
var preview_note: Label
var _area_legend: Label
var _legend_back: PanelContainer
var name_label: Label
var grade_chip: PanelContainer
var objective_chip: PanelContainer
var grade_note: Label
var facts_grid: GridContainer
var description_label: Label
var prepare_button: Button
var reset_button: Button            # yalnız paket harekâtında: kalıcı dünyayı sıfırlar (KURALLAR §160)
var reset_dialog: ConfirmationDialog
var maps: Node

var _scroll: ScrollContainer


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
	_build()
	maps = MissionMaps.new()
	maps.rendered.connect(_on_map)
	add_child(maps)
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	_fill_cards()
	maps.render(catalog, cards.keys())
	if cards.has(mission_id):
		cards[mission_id].grab_focus.call_deferred()   # klavye odağı (UX-15): oklarla kartlar arasında gezilir


# --- Kuruluş -----------------------------------------------------------------------------------------------------

func _build() -> void:
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title(Texts.t("cc.caption"), Texts.t("mission_center.title"))
	shell.show_back(Texts.t("cc.back_to_cc"))
	MainNav.attach(shell, catalog, "missions", not state.history.is_empty())
	shell.back_requested.connect(_go_back)
	var ready_count := 0
	for entry in state.aircraft:
		if int(entry["repair_days"]) <= 0:
			ready_count += 1
	shell.set_status("ready", Texts.t("cc.kpi_ready"), str(ready_count), UiTokens.ACCENT)
	shell.set_status("credits", Texts.t("cc.credits"), UiFormat.group_digits(state.credits), UiTokens.WARNING)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	shell.content.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	left.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	row.add_child(left)
	var hint := Label.new()
	hint.theme_type_variation = "KitMuted"
	hint.text = Texts.t("mission_center.hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(hint)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.resized.connect(_update_columns)
	left.add_child(_scroll)
	_sections = VBoxContainer.new()
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	_scroll.add_child(_sections)
	_build_details(row)


func _build_details(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(UiTokens.px(560), 0)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	panel.add_child(column)
	var frame := PanelContainer.new()
	frame.clip_contents = true
	# Görsel 16:9 kesilmeden; çok geniş ekranda (21:9) yükseklik sınırlanır, eylem düğmesi ekranda kalır.
	frame.resized.connect(func(): frame.custom_minimum_size.y = minf(roundf(frame.size.x * 9.0 / 16.0), UiTokens.px(PREVIEW_MAX_HEIGHT)))
	var box := StyleBoxFlat.new()   # görsel çerçevenin kenarına kadar uzanır
	box.bg_color = UiTokens.BG_BASE
	box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS))
	frame.add_theme_stylebox_override("panel", box)
	column.add_child(frame)
	preview = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(preview)
	var overlay := MarginContainer.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		overlay.add_theme_constant_override("margin_" + side, UiTokens.px(UiTokens.SPACE_S))
	frame.add_child(overlay)
	var layers := VBoxContainer.new()
	overlay.add_child(layers)
	preview_note = Label.new()
	preview_note.theme_type_variation = "KitCaption"
	preview_note.text = Texts.t("mission_center.preparing")
	preview_note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layers.add_child(preview_note)
	_legend_back = PanelContainer.new()   # açıklama haritanın üzerinde okunur kalsın
	_legend_back.size_flags_horizontal = Control.SIZE_SHRINK_END
	var back_box := StyleBoxFlat.new()
	back_box.bg_color = Color(UiTokens.BG_BASE, 0.78)
	back_box.set_corner_radius_all(UiTokens.px(6))
	back_box.set_content_margin_all(UiTokens.px(UiTokens.SPACE_XS))
	back_box.content_margin_left = UiTokens.px(UiTokens.SPACE_S)
	back_box.content_margin_right = UiTokens.px(UiTokens.SPACE_S)
	_legend_back.add_theme_stylebox_override("panel", back_box)
	layers.add_child(_legend_back)
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	_legend_back.add_child(legend)
	_legend(legend, "aircraft", UiTokens.ACCENT, Texts.t("mission_center.legend_base"))
	_area_legend = _legend(legend, "mission", UiTokens.WARNING, Texts.t("mission_center.legend_area"))

	name_label = Label.new()
	name_label.theme_type_variation = "KitScreenTitle"
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(name_label)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(chips)
	grade_chip = StatusChip.make(StatusChip.Kind.NEUTRAL, "", "stats")
	chips.add_child(grade_chip)
	objective_chip = StatusChip.make(StatusChip.Kind.INFO, "", "mission")
	chips.add_child(objective_chip)
	grade_note = Label.new()
	grade_note.theme_type_variation = "KitCaption"
	grade_note.text = Texts.t("mission_center.grade_note")
	column.add_child(grade_note)
	facts_grid = GridContainer.new()
	facts_grid.columns = 2
	facts_grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_XL))
	facts_grid.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_XS))
	column.add_child(facts_grid)
	var text_scroll := ScrollContainer.new()
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	text_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(text_scroll)
	description_label = Label.new()
	description_label.theme_type_variation = "KitBody"
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_scroll.add_child(description_label)
	prepare_button = ActionButton.make(Texts.t("mission_center.prepare"), ActionButton.Kind.PRIMARY, "play")
	prepare_button.activated.connect(_on_prepare)
	column.add_child(prepare_button)
	reset_button = ActionButton.make(Texts.t("mission_center.reset"), ActionButton.Kind.SECONDARY, "back")
	reset_button.activated.connect(func(): reset_dialog.ask(Texts.t("mission_center.reset"), Texts.t("mission_center.reset_confirm"),
		Texts.t("mission_center.reset_ok"), Texts.t("menu.new_game_cancel")))
	column.add_child(reset_button)
	reset_dialog = ConfirmDialog.new()
	reset_dialog.confirmed.connect(_on_reset_confirmed)
	add_child(reset_dialog)


func _legend(parent: Control, icon_name: String, color: Color, text: String) -> Label:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	parent.add_child(item)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(icon_name, color, 16)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	item.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = "KitCaption"
	label.text = text
	label.add_theme_color_override("font_color", color)
	item.add_child(label)
	return label


## Sütun sayısı ekran genişliğine göre: 720p'de üç, dar pencerede daha az.
func _update_columns() -> void:
	var gap := UiTokens.px(UiTokens.SPACE_M)
	for grid in section_grids.values():
		grid.columns = clampi(int((_scroll.size.x + gap) / (UiTokens.px(CARD_WIDTH) + gap)), 1, 4)


# --- Liste ve seçim ----------------------------------------------------------------------------------------------

func _add_section(key: String, missions: Array) -> GridContainer:
	if not missions.is_empty():
		var title := Texts.t("mission_center.group_" + key) if key in ["training", "career", "free_flight"] else str(catalog.get_map(missions[0]["map_id"])["display_name"])
		var completed := 0
		for mission in missions:
			if state.best_scores.has(mission["id"]):
				completed += 1
		var heading := Label.new()
		heading.text = title if key == "free_flight" else Texts.t("mission_center.progress", [title, completed, missions.size()])
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heading.add_theme_color_override("font_color", UiTokens.ACCENT)
		_sections.add_child(heading)
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_M))
	grid.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_M))
	_sections.add_child(grid)
	section_grids[key] = grid
	if card_grid == null:
		card_grid = grid
	return grid


func _fill_cards() -> void:
	var missions: Array = catalog.get_available_missions()
	if missions.is_empty():
		var empty: VBoxContainer = EmptyState.new()
		_add_section("empty", []).add_child(empty)
		empty.setup(Texts.t("mission_center.empty_title"), Texts.t("mission_center.empty_message"), "mission")
		select("")
		return
	var groups := {}
	for mission in missions:
		var key := str(mission.get("world_id", mission.get("category", "career")))
		if mission.has("package_version"):
			key = "free_flight" if mission.get("free_flight", false) else "package_" + str(mission.map_id)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mission)
	for key in groups:
		var grid := _add_section(key, groups[key])
		_fill_section(grid, groups[key])
	_update_columns()
	if not cards.has(mission_id):
		# Varsayılan ilk görevdir. Eğitim listesinde sıradaki (kilidi açık, henüz tamamlanmamış) eğitim seçilir (§78).
		mission_id = str(missions[0]["id"])
		for mission in (missions if str(missions[0].get("category", "career")) == "training" else []):
			var id := str(mission["id"])
			if mission.has("package_version"):
				continue
			if not state.best_scores.has(id) and catalog.mission_requirement(id, state.best_scores, state) == "":
				mission_id = id
				break
	select(mission_id)
	await get_tree().process_frame   # yerleşim bitince seçili kart görünür alana kaydırılır
	if is_inside_tree() and cards.has(mission_id):
		var selected: Control = cards[mission_id]
		_scroll.ensure_control_visible(selected)
		var grid: GridContainer = selected.get_parent()
		if selected.get_index() < grid.columns:
			var heading: Control = _sections.get_child(grid.get_index() - 1)
			if selected.get_global_rect().end.y - heading.global_position.y <= _scroll.size.y:
				_scroll.scroll_vertical = roundi(heading.position.y)


func _fill_section(grid: GridContainer, missions: Array) -> void:
	for mission in missions:
		var id := str(mission["id"])
		var card: PanelContainer = SelectableCard.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		card.setup(str(mission["display_name"]), _subtitle(mission), MissionMaps.preview(id, catalog), "mission", 190.0)
		var grade := str(mission.get("grade", ""))
		if GRADE_KINDS.has(grade):
			card.add_footer(StatusChip.make(GRADE_KINDS[grade], Texts.t("mission_center.grade_" + grade), "stats"))
		var best: Variant = state.best_scores.get(id)
		var required: String = catalog.mission_requirement(id, state.best_scores, state)
		if required != "":   # sıradaki eğitim tamamlanmadan açılmaz (§78); hangisi olduğu kartta yazar
			card.add_footer(StatusChip.make(StatusChip.Kind.NEUTRAL, _requirement_text(id, required, true)))
		elif not mission.get("free_flight", false):
			card.add_footer(StatusChip.make(StatusChip.Kind.INFO, Texts.t("mission_center.card_best", [int(best)]), "stats")
				if best != null else StatusChip.make(StatusChip.Kind.NEUTRAL, Texts.t("mission_center.card_new")))
		card.set_meta("mission_id", id)
		card.chosen.connect(select.bind(id))
		card.focus_entered.connect(select.bind(id))   # klavye oklarıyla gezinti seçer
		cards[id] = card


## Kilit yazısı. Paket görevi (Girit) bütün eğitimleri ister: tek eğitim adı yanıltır, kaçının bittiği yazılır.
func _requirement_text(id: String, required: String, short: bool) -> String:
	var required_name := str(catalog.get_mission(required).get("display_name", required))
	if catalog.packages.missions.has(id) and str(catalog.get_mission(required).get("category", "")) == "training":
		var trainings: Array = catalog.get_all_missions().filter(func(m): return m.get("category") == "training")
		var done: int = trainings.filter(func(m): return state.best_scores.has(m.id)).size()
		if short:
			return Texts.t("mission_center.card_requires_training", [done, trainings.size()])
		return Texts.t("mission_center.locked_training", [trainings.size(), done, trainings.size(), required_name])
	return Texts.t("mission_center.card_requires", [_short_name(required_name)]) if short else Texts.t("mission_center.locked_reason", [required_name])


## "Eğitim 6: Mezuniyet" → "Eğitim 6": kart etiketine sığsın.
func _short_name(mission_name: String) -> String:
	return mission_name.get_slice(":", 0)


func _subtitle(mission: Dictionary) -> String:
	var map: Dictionary = catalog.get_map(str(mission["map_id"]))
	return Texts.t("mission_center.card_subtitle", [str(map.get("display_name", mission["map_id"])),
		Texts.t("mission_center.group_free_flight" if mission.get("free_flight", false) else "route.route" if mission.has("route") else "mission_center.objective_" + str(mission["objective"]))])


## Seçili görevi gösterir: kart vurgusu, harita görseli, derece, bilgiler ve açıklama. Kayıt değişmez.
func select(id: String) -> void:
	mission_id = id
	for key in cards:
		cards[key].set_selected(key == id)
	_legend_back.visible = not catalog.packages.missions.has(id)
	var mission: Dictionary = catalog.get_mission(id) if id != "" else {}
	var has := not mission.is_empty()
	for node in [name_label, grade_chip, objective_chip, grade_note, facts_grid, prepare_button]:
		node.visible = has
	description_label.text = str(mission.get("description", ""))
	var steps: Array = mission.get("steps", [])
	if not steps.is_empty():   # eğitim: adımlar açık liste olarak (§78)
		var lines := PackedStringArray([description_label.text, "", Texts.t("mission_center.steps_title")])
		for i in steps.size():
			lines.append("%d. %s" % [i + 1, str(steps[i])])
		description_label.text = "\n".join(lines)
	var required: String = catalog.mission_requirement(id, state.best_scores, state) if has else ""
	prepare_button.set_blocked("" if required == "" else _requirement_text(id, required, false))
	reset_button.visible = has and OperationReset.applies(catalog, id)
	if reset_button.visible:
		reset_button.set_blocked(OperationReset.blocked_reason(state, catalog, id))
	if not has:
		preview.texture = null
		preview_note.text = ""
		return
	_area_legend.text = Texts.t("route.stops" if mission.has("route") else "mission_center.legend_area")
	name_label.text = str(mission["display_name"])
	var grade := str(mission.get("grade", ""))
	grade_chip.visible = GRADE_KINDS.has(grade)
	grade_note.visible = grade_chip.visible
	if grade_chip.visible:
		grade_chip.setup(GRADE_KINDS[grade], Texts.t("mission_center.grade_" + grade), "stats")
	objective_chip.setup(StatusChip.Kind.INFO, Texts.t("mission_center.group_free_flight" if mission.get("free_flight", false) else "route.route" if mission.has("route") else "mission_center.objective_" + str(mission["objective"])), "mission")
	facts_grid.visible = not mission.get("free_flight", false)
	if facts_grid.visible:
		_fill_facts(mission)
	# Harita açıklamasını üs simgesinin karşı tarafına al.
	var map: Dictionary = catalog.get_map(str(mission["map_id"]))
	var base_x := float(map["spawn_points"][0]["position"][0])
	var middle := MissionMaps.view_rect(map, mission).get_center().x
	_legend_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if base_x > middle else Control.SIZE_SHRINK_END
	preview.texture = MissionMaps.preview(id, catalog)
	preview_note.text = "" if preview.texture != null else Texts.t("mission_center.preparing")


func _fill_facts(mission: Dictionary) -> void:
	for child in facts_grid.get_children():
		facts_grid.remove_child(child)
		child.queue_free()
	var id := str(mission["id"])
	var map: Dictionary = catalog.get_map(str(mission["map_id"]))
	var attempts := 0
	var wins := 0
	for item in state.history:
		if str(item.get("mission_id", "")) == id:
			attempts += 1
			wins += 1 if item.get("success", false) else 0
	var best: Variant = state.best_scores.get(id)
	var rows := [
		[Texts.t("mission_center.map"), str(map.get("display_name", mission["map_id"]))],
		[Texts.t("mission_center.time_limit"), Texts.t("mission_center.time_value",
			[roundi(float(mission["time_limit_seconds"]) / 60.0)]) if float(mission["time_limit_seconds"]) > 0.0
			else Texts.t("mission_center.time_none")],
		[Texts.t("route.stops" if mission.has("route") else "mission_center.targets_" + str(mission["objective"])), str(CatalogLoader.objective_count(mission))],
		[Texts.t("mission_center.best"), str(int(best)) if best != null else "—"],
		[Texts.t("mission_center.record"), Texts.t("mission_center.record_value", [wins, attempts])
			if attempts > 0 else Texts.t("mission_center.record_none")],
	]
	for row in rows:
		var key := Label.new()
		key.theme_type_variation = "KitMuted"
		key.text = row[0]
		facts_grid.add_child(key)
		var value := Label.new()
		value.theme_type_variation = "KitBody"
		value.text = row[1]
		facts_grid.add_child(value)


func get_fact(label: String) -> String:
	for i in range(0, facts_grid.get_child_count() - 1, 2):
		if (facts_grid.get_child(i) as Label).text == label:
			return (facts_grid.get_child(i + 1) as Label).text
	return ""


func _on_map(id: String, texture: Texture2D) -> void:
	if cards.has(id):
		cards[id].set_thumbnail(texture, "mission")
	if id == mission_id:
		preview.texture = texture
		preview_note.text = ""


# --- Eylemler ----------------------------------------------------------------------------------------------------

## Hazırlık ekranı bu görev seçili açılır; uçak, ekipman ve ortam orada seçilir.
func _on_prepare() -> void:
	if not catalog.is_mission_open(mission_id, state.best_scores, state):
		return
	SceneFlow.go_to_preparation(get_tree(), catalog, mission_id, "", "", "missions")


## Onaydan sonra harekâtın kalıcı dünyası silinir; düğme "sıfırlanacak kayıt yok" gerekçesiyle kapanır.
func _on_reset_confirmed() -> void:
	OperationReset.apply(state, catalog, mission_id)
	select(mission_id)


func _go_back() -> void:
	SceneFlow.go_to_base(get_tree(), catalog)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup(ErrorOverlay.data_title(), messages)
	add_child(overlay)
