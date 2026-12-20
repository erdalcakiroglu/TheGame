extends Control
## Görev Kayıtları (UI/UX v2.0 §24.2–24.3, UI-08): iki sekme.
## - Geçmiş: üs günü, hava aracı, görev, sonuç ve puan sütunları; en yeni üstte; sonuç ve görev filtresi; sayfalama.
##   Yanda görev başına en iyi puan (kaydın best_scores alanı; yeni sıralama/ödül yok).
## - İstatistik: yalnız kayıttaki geçmişten hesaplanır (toplam, başarı oranı, ortalama/en yüksek puan,
##   tamamlanan görev; görev ve hava aracı bazında). Yeni telemetri tutulmaz.
## Ekran kaydı yalnız okur. Geçmiş satırı ayrıntı tutmadığı için satır seçimi ayrıntı açmaz.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const MainNav := preload("res://scripts/ui/kit/main_nav.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const KpiCard := preload("res://scripts/ui/kit/components/kpi_card.gd")
const EmptyState := preload("res://scripts/ui/kit/components/empty_state.gd")

const TABS := ["history", "stats"]
const RESULT_FILTERS := ["all", "success", "failed"]
const PAGE_SIZE := 10
## Geçmiş tablosu sütunları (1080p referans genişlik; 0: kalan alanı oranla paylaşır).
const COLUMNS := [
	{"id": "day", "width": 120.0},
	{"id": "aircraft", "width": 0.0, "ratio": 1.0},
	{"id": "mission", "width": 0.0, "ratio": 1.4},
	{"id": "result", "width": 170.0},
	{"id": "score", "width": 130.0},
]

## SceneFlow verir: katalog ve açılacak sekme.
var catalog: RefCounted = null
var tab_id := "history"

var state: RefCounted
var shell: Control
var tab_buttons := {}           # history / stats -> Button
var pages := {}                 # history / stats -> Control
var result_filter := "all"
var mission_filter := ""        # boş: bütün görevler
var page := 0
var filter_buttons := {}        # all / success / failed -> Button
var mission_picker: OptionButton
var table_rows: VBoxContainer   # geçmiş satırları (yalnız görünen sayfa)
var count_label: Label
var pager: HBoxContainer
var page_label: Label
var prev_button: Button
var next_button: Button
var best_list: VBoxContainer
var stats: Dictionary = {}
var stat_cards := {}            # total / rate / score / completed -> KpiCard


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
	stats = compute_stats(state.history, state.best_scores, catalog)
	if not TABS.has(tab_id):
		tab_id = "history"
	_build()
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	refresh_history()
	set_tab(tab_id)
	tab_buttons[tab_id].grab_focus.call_deferred()   # klavye odağı (UX-15)


# --- Hesap (yalnız geçmişten) ------------------------------------------------------------------------------------

## Geçmişten türetilen istatistikler. En iyi puanlar kaydın best_scores alanından okunur (yeniden hesaplanmaz).
static func compute_stats(history: Array, best_scores: Dictionary, source: RefCounted) -> Dictionary:
	var result := {"total": history.size(), "successes": 0, "failures": 0, "rate": 0, "average": 0, "top": 0,
		"completed": 0, "mission_total": source.get_scored_missions().size(), "missions": {}, "aircraft": {}, "aircraft_order": []}
	var score_sum := 0
	for item in history:
		var success := bool(item.get("success", false))
		var score := int(item.get("score", 0))
		result["successes" if success else "failures"] += 1
		score_sum += score
		result["top"] = maxi(result["top"], score)
		var mission_id := str(item.get("mission_id", ""))
		var mission: Dictionary = result["missions"].get(mission_id, {"flights": 0, "successes": 0})
		mission["flights"] += 1
		mission["successes"] += 1 if success else 0
		result["missions"][mission_id] = mission
		var uid := str(item.get("aircraft_uid", ""))
		if not result["aircraft"].has(uid):
			result["aircraft_order"].append(uid)
		var aircraft: Dictionary = result["aircraft"].get(uid, {"name": "?", "flights": 0, "successes": 0})
		aircraft["flights"] += 1
		aircraft["successes"] += 1 if success else 0
		if item.has("aircraft_name"):
			aircraft["name"] = str(item["aircraft_name"])   # en son kullanılan ad
		result["aircraft"][uid] = aircraft
	if history.size() > 0:
		result["rate"] = roundi(100.0 * result["successes"] / history.size())
		result["average"] = roundi(float(score_sum) / history.size())
	for mission in source.get_scored_missions():
		if best_scores.has(str(mission["id"])):
			result["completed"] += 1
	# En çok uçan uçak üstte; eşitlikte ilk uçan önce (sıralama kararlı olsun diye ilk uçuş sırası ikinci ölçüt).
	var first_seen: Array = result["aircraft_order"].duplicate()
	var aircraft: Dictionary = result["aircraft"]
	result["aircraft_order"].sort_custom(func(a, b):
		var fa := int(aircraft[a]["flights"])
		var fb := int(aircraft[b]["flights"])
		return fa > fb or fa == fb and first_seen.find(a) < first_seen.find(b))
	return result


## Filtreye uyan geçmiş satırları, en yeni önce (kayıttaki sıranın tersi).
func filtered_history() -> Array:
	var rows: Array = []
	for i in range(state.history.size() - 1, -1, -1):
		var item: Dictionary = state.history[i]
		var success := bool(item.get("success", false))
		if result_filter == "success" and not success or result_filter == "failed" and success:
			continue
		if mission_filter != "" and str(item.get("mission_id", "")) != mission_filter:
			continue
		rows.append(item)
	return rows


func page_count() -> int:
	return maxi(1, ceili(filtered_history().size() / float(PAGE_SIZE)))


# --- Kuruluş -----------------------------------------------------------------------------------------------------

func _build() -> void:
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title(Texts.t("cc.caption"), Texts.t("records.title"))
	shell.show_back(Texts.t("cc.back_to_cc"))
	MainNav.attach(shell, catalog, tab_id, not state.history.is_empty(), _on_nav_local)
	shell.back_requested.connect(_go_back)
	shell.set_status("day", Texts.t("cc.day"), str(state.day))
	shell.set_status("missions", Texts.t("records.status_missions"), str(state.history.size()))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	shell.content.add_child(column)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(tabs)
	var group := ButtonGroup.new()
	for id in TABS:
		var button := Button.new()
		button.theme_type_variation = "KitSecondary"
		button.toggle_mode = true
		button.button_group = group
		button.text = Texts.t("records.tab_" + id)
		button.icon = UiIcons.texture("history" if id == "history" else "stats", Color.WHITE, 18)
		button.custom_minimum_size = Vector2(UiTokens.px(200), UiTokens.px(44))
		button.pressed.connect(set_tab.bind(id))
		tabs.add_child(button)
		tab_buttons[id] = button
	pages["history"] = _build_history_page(column)
	pages["stats"] = _build_stats_page(column)


func _build_history_page(parent: Control) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	parent.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.4
	left.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	row.add_child(left)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	left.add_child(filters)
	var group := ButtonGroup.new()
	for id in RESULT_FILTERS:
		var button := Button.new()
		button.theme_type_variation = "KitSecondary"
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(UiTokens.px(150), UiTokens.px(40))
		button.set_pressed_no_signal(id == result_filter)
		button.pressed.connect(set_result_filter.bind(id))
		filters.add_child(button)
		filter_buttons[id] = button
	mission_picker = OptionButton.new()
	mission_picker.clip_text = true
	mission_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_picker.custom_minimum_size = Vector2(UiTokens.px(260), UiTokens.px(40))
	mission_picker.add_item(Texts.t("records.all_missions"))
	mission_picker.set_item_metadata(0, "")
	for mission_id in _flown_missions():
		mission_picker.add_item(_mission_name(mission_id))
		mission_picker.set_item_metadata(mission_picker.item_count - 1, mission_id)
	mission_picker.item_selected.connect(func(index: int): set_mission_filter(str(mission_picker.get_item_metadata(index))))
	filters.add_child(mission_picker)

	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(panel)
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	panel.add_child(table)
	var header := _table_row(table)
	for column in COLUMNS:
		var label := _cell(header, column, Texts.t("records.col_" + column["id"]), "KitCaption")
		if column["id"] == "score":
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	table.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.add_child(scroll)
	table_rows = VBoxContainer.new()
	table_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_rows.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	scroll.add_child(table_rows)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	left.add_child(foot)
	count_label = Label.new()
	count_label.theme_type_variation = "KitMuted"
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(count_label)
	pager = HBoxContainer.new()
	pager.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	foot.add_child(pager)
	prev_button = ActionButton.make(Texts.t("records.prev"), ActionButton.Kind.ICON, "back")
	prev_button.activated.connect(func(): set_page(page - 1))
	pager.add_child(prev_button)
	page_label = Label.new()
	page_label.theme_type_variation = "KitBody"
	page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pager.add_child(page_label)
	next_button = ActionButton.make(Texts.t("records.next"), ActionButton.Kind.ICON, "forward")
	next_button.activated.connect(func(): set_page(page + 1))
	pager.add_child(next_button)

	best_list = _side_panel(row, Texts.t("records.best_title"))
	_fill_best()
	return row


## Görev başına en iyi puan: yalnız puanı olan görevler, katalog sırasıyla; kalanı tek satırda sayılır (§144).
func _fill_best() -> void:
	var untried := 0
	for mission in catalog.get_scored_missions():
		var best: Variant = state.best_scores.get(str(mission["id"]))
		if best == null:
			untried += 1
			continue
		var line := _pair(best_list, str(mission["display_name"]), UiFormat.group_digits(int(best)))
		line.set_meta("mission_id", str(mission["id"]))
		line.get_child(1).add_theme_color_override("font_color", UiTokens.ACCENT)
	if untried > 0:
		var note := Label.new()
		note.theme_type_variation = "KitMuted"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.text = Texts.t("records.best_untried", [untried])
		best_list.add_child(note)


func _build_stats_page(parent: Control) -> Control:
	var page_root := VBoxContainer.new()
	page_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_root.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	parent.add_child(page_root)
	if int(stats["total"]) == 0:
		var empty: VBoxContainer = EmptyState.new()
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page_root.add_child(empty)
		empty.setup(Texts.t("records.stats_empty_title"), Texts.t("records.stats_empty"), "stats", Texts.t("cc.history_empty_action"))
		empty.action.connect(_to_missions)
		return page_root
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	page_root.add_child(cards)
	_stat_card(cards, "total", "records.stat_total", "mission", UiTokens.TEXT_PRIMARY, str(stats["total"]),
		Texts.t("records.stat_total_sub", [stats["successes"], stats["failures"]]))
	_stat_card(cards, "rate", "records.stat_rate", "check", UiTokens.ACCENT, "%%%d" % int(stats["rate"]),
		Texts.t("records.stat_rate_sub", [stats["successes"], stats["total"]]))
	_stat_card(cards, "score", "records.stat_average", "stats", UiTokens.INFO, UiFormat.group_digits(int(stats["average"])),
		Texts.t("records.stat_top", [UiFormat.group_digits(int(stats["top"]))]))
	_stat_card(cards, "completed", "records.stat_completed", "overview", UiTokens.WARNING,
		"%d/%d" % [int(stats["completed"]), int(stats["mission_total"])], Texts.t("records.stat_completed_sub"))
	stat_cards["completed"].set_capacity(int(stats["completed"]), int(stats["mission_total"]))

	var panels := HBoxContainer.new()
	panels.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panels.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	page_root.add_child(panels)
	var by_mission := _side_panel(panels, Texts.t("records.by_mission"))
	by_mission.get_parent().get_parent().get_parent().size_flags_stretch_ratio = 1.3   # gövde → kaydırma → sütun → panel
	for mission_id in _flown_missions():
		var entry: Dictionary = stats["missions"][mission_id]
		var best: Variant = state.best_scores.get(mission_id)
		_pair(by_mission, _mission_name(mission_id), Texts.t("records.mission_row", [entry["flights"], entry["successes"],
			UiFormat.group_digits(int(best)) if best != null else "—"]))
	var by_aircraft := _side_panel(panels, Texts.t("records.by_aircraft"))
	for uid in stats["aircraft_order"]:
		var entry: Dictionary = stats["aircraft"][uid]
		_pair(by_aircraft, str(entry["name"]), Texts.t("records.aircraft_row", [entry["flights"], entry["successes"]]))
	return page_root


func _stat_card(parent: Control, id: String, caption_key: String, icon_name: String, color: Color, value: String, sub: String) -> void:
	var card: PanelContainer = KpiCard.new()
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_ARROW
	parent.add_child(card)
	card.setup(Texts.t(caption_key), icon_name, color)
	card.set_value(value, sub)
	stat_cards[id] = card


## Başlıklı yüzey paneli (kaydırılabilir gövde). Gövde kutusunu döndürür.
func _side_panel(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	panel.add_child(column)
	var label := Label.new()
	label.theme_type_variation = "KitPanelTitle"
	label.text = title
	column.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	scroll.add_child(body)
	return body


## Solda ad (kısaltılır), sağda değer.
func _pair(parent: Control, name: String, value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	parent.add_child(row)
	var key := Label.new()
	key.theme_type_variation = "KitBody"
	key.text = name
	key.tooltip_text = name
	key.mouse_filter = Control.MOUSE_FILTER_PASS
	key.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(key)
	var label := Label.new()
	label.theme_type_variation = "KitMuted"
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(label)
	return row


func _table_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	row.custom_minimum_size = Vector2(0, UiTokens.px(40))
	parent.add_child(row)
	return row


func _cell(row: HBoxContainer, column: Dictionary, text: String, variation: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	_size_cell(label, column)
	row.add_child(label)
	return label


func _size_cell(control: Control, column: Dictionary) -> void:
	if float(column["width"]) > 0.0:
		control.custom_minimum_size.x = UiTokens.px(float(column["width"]))
	else:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		control.size_flags_stretch_ratio = float(column["ratio"])
		control.custom_minimum_size.x = UiTokens.px(80)


## Geçmişte geçen görevler: katalog sırasıyla, katalogda olmayan kimlikler sonda.
func _flown_missions() -> Array:
	var flown: Array = []
	for item in state.history:
		var id := str(item.get("mission_id", ""))
		if not flown.has(id):
			flown.append(id)
	var ordered: Array = []
	for mission in catalog.get_all_missions():
		if flown.has(str(mission["id"])):
			ordered.append(str(mission["id"]))
	for id in flown:
		if not ordered.has(id):
			ordered.append(id)
	return ordered


func _mission_name(mission_id: String) -> String:
	return str(catalog.get_mission(mission_id).get("display_name", mission_id if mission_id != "" else "?"))


# --- Güncelleme --------------------------------------------------------------------------------------------------

func set_tab(id: String) -> void:
	if not TABS.has(id):
		return
	tab_id = id
	if shell != null:
		shell.select_nav(id)
	tab_buttons[id].set_pressed_no_signal(true)
	for key in pages:
		pages[key].visible = key == id


func set_result_filter(id: String) -> void:
	result_filter = id
	filter_buttons[id].set_pressed_no_signal(true)
	page = 0
	refresh_history()


func set_mission_filter(mission_id: String) -> void:
	mission_filter = mission_id
	for i in mission_picker.item_count:
		if str(mission_picker.get_item_metadata(i)) == mission_id:
			mission_picker.select(i)
	page = 0
	refresh_history()


func set_page(index: int) -> void:
	page = clampi(index, 0, page_count() - 1)
	refresh_history()


## Görünen sayfa yeniden yazılır (en fazla PAGE_SIZE satır; uzun geçmişte de düğüm sayısı sabit kalır).
func refresh_history() -> void:
	for id in RESULT_FILTERS:
		var count := 0
		for item in state.history:
			var success := bool(item.get("success", false))
			if id == "all" or (id == "success") == success:
				count += 1
		filter_buttons[id].text = Texts.t("records.filter_" + id, [count])
	for child in table_rows.get_children():
		table_rows.remove_child(child)
		child.queue_free()
	var rows := filtered_history()
	page = clampi(page, 0, page_count() - 1)
	if state.history.is_empty():
		var empty: VBoxContainer = _empty_rows("cc.history_empty_title", "cc.history_empty", "cc.history_empty_action")
		empty.action.connect(_to_missions)
	elif rows.is_empty():
		var empty: VBoxContainer = _empty_rows("records.filter_empty_title", "records.filter_empty", "records.clear_filter")
		empty.action.connect(clear_filters)
	for item in rows.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE):
		_history_row(item)
	count_label.text = Texts.t("records.count", [rows.size(), state.history.size()])
	count_label.visible = not state.history.is_empty()
	pager.visible = page_count() > 1
	page_label.text = Texts.t("records.page", [page + 1, page_count()])
	prev_button.set_blocked("" if page > 0 else Texts.t("records.first_page"))
	next_button.set_blocked("" if page < page_count() - 1 else Texts.t("records.last_page"))


func _history_row(item: Dictionary) -> void:
	var row := _table_row(table_rows)
	row.set_meta("item", item)
	var success := bool(item.get("success", false))
	_cell(row, COLUMNS[0], Texts.t("records.day", [int(item.get("day", 0))]) if item.has("day") else "—", "KitMuted")
	_cell(row, COLUMNS[1], str(item.get("aircraft_name", "?")), "KitBody")
	var mission := _cell(row, COLUMNS[2], _mission_name(str(item.get("mission_id", ""))), "KitBody")
	if item.has("elapsed") and item.has("credit_delta"):
		var seconds := int(item["elapsed"])
		mission.mouse_filter = Control.MOUSE_FILTER_PASS
		mission.tooltip_text = Texts.t("records.flight_details", [seconds / 60, seconds % 60, int(item["credit_delta"])])
	var chip_box := HBoxContainer.new()
	_size_cell(chip_box, COLUMNS[3])
	row.add_child(chip_box)
	chip_box.add_child(StatusChip.make(StatusChip.Kind.SUCCESS if success else StatusChip.Kind.FAILED,
		Texts.t("cc.history_success" if success else "cc.history_failed")))
	var score := _cell(row, COLUMNS[4], UiFormat.group_digits(int(item.get("score", 0))), "KitBody")
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _empty_rows(title_key: String, message_key: String, action_key: String) -> VBoxContainer:
	var empty: VBoxContainer = EmptyState.new()
	empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_rows.add_child(empty)
	empty.setup(Texts.t(title_key), Texts.t(message_key), "history", Texts.t(action_key))
	return empty


func clear_filters() -> void:
	result_filter = "all"
	filter_buttons["all"].set_pressed_no_signal(true)
	set_mission_filter("")


# --- Eylemler ----------------------------------------------------------------------------------------------------

func _to_missions() -> void:
	SceneFlow.go_to_mission_center(get_tree(), catalog)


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


## Yan menü (§143): Geçmiş ve İstatistik bu ekranın sekmeleridir.
func _on_nav_local(id: String) -> bool:
	if id != "history" and id != "stats":
		return false
	set_tab(id)
	return true
