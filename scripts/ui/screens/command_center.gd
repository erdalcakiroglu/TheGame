extends Control
## Komuta Merkezi (UI/UX v2.0 §18, UI-03): yeni arayüzde üs ekranı. Üst şeritte üs günü, kredi ve filo; dört özet
## göstergesi (göreve hazır, bakımda, tedarikte, hangar doluluğu), filo özeti, bakım/tedarik bildirimleri ve son görevler.
## Sayılar kayıttan (FleetState) okunur; kalıcı durumu yalnız "Sonraki Gün" komutu değiştirir (DayReport → FleetRules).
## Hangar, Görev Merkezi, Tedarik ve Bakım, Kayıtlar (geçmiş, istatistik) yeni ekranlardır. İstatistik, geçmiş boşken
## menüde gizlenir (§24.3).

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const DayReport := preload("res://scripts/ui/day_report.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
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
const Toast := preload("res://scripts/ui/kit/components/toast.gd")
const SettingsPanel := preload("res://scripts/ui/screens/settings_panel.gd")
const SuspendedMission := preload("res://scripts/core/suspended_mission.gd")
const ConfirmDialog := preload("res://scripts/ui/kit/components/confirm_dialog.gd")

const HISTORY_ROWS := 5
const NAV := MainNav.NAV

## Menü yüklenmiş kataloğu verir; verilmezse ekran kendisi yükler (SceneFlow.go_to_base ile aynı arayüz).
var catalog: RefCounted = null
var state: RefCounted
var shell: Control
var next_card: PanelContainer
var next_title: Label
var next_detail: Label
var next_prepare: Button
var next_mission_id := ""
var open_panel := ""   # açılışta gösterilecek katman ("settings")
var next_day_button: Button
var kpis := {}                 # ready / maintenance / supply / hangar -> KpiCard
var fleet_list: VBoxContainer
var depot_list: GridContainer   # mühimmat deposu, iki sütun (KURALLAR §72)
var maintenance_list: VBoxContainer
var history_list: VBoxContainer
var settings_panel: Control
var toast: PanelContainer
var last_report := ""
var suspended := {}            # askıdaki görev: SuspendedMission.check()
var suspended_card: PanelContainer
var suspended_title: Label
var suspended_detail: Label
var resume_button: Button
var abandon_button: Button
var abandon_dialog: ConfirmationDialog

var _sfx: Node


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
	suspended = SuspendedMission.check(catalog)
	_build_shell()
	_build_overview()
	settings_panel = SettingsPanel.new()
	settings_panel.languages = catalog.settings["languages"]
	settings_panel.language_changed.connect(func(id: String):
		catalog.localize(id)   # katalog adları yeni dilden
		SceneFlow.go_to_base(get_tree(), catalog))
	settings_panel.closed.connect(func():
		shell.select_nav("overview")
		shell.get_nav_button("settings").grab_focus())
	add_child(settings_panel)
	toast = Toast.new()
	add_child(toast)
	abandon_dialog = ConfirmDialog.new()
	abandon_dialog.confirmed.connect(_on_abandon_confirmed)
	add_child(abandon_dialog)
	_sfx = SfxPlayer.new()
	_sfx.setup(catalog)
	add_child(_sfx)
	settings_panel.build()
	_sfx.attach_buttons(self)
	refresh()
	if str(suspended.get("notice", "")) != "":
		toast.show_message(suspended["notice"], Toast.Kind.WARNING, 8.0)
	shell.get_nav_button("overview").grab_focus.call_deferred()   # klavye odağı (UX-15)
	if open_panel == "settings":   # alt ekranın menüsünden gelindi (§143)
		open_panel = ""
		_on_nav.call_deferred("settings")
		shell.select_nav("settings")


# --- Kuruluş -----------------------------------------------------------------------------------------------------

func _build_shell() -> void:
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title(Texts.t("cc.caption"), Texts.t("cc.title"))
	shell.show_back(Texts.t("cc.back"))
	shell.back_requested.connect(func(): SceneFlow.go_to_menu(get_tree()))
	for item in NAV:
		var label := Texts.t("cc.nav_" + item["id"])
		shell.add_nav(item["id"], label, item["icon"])
	# Geçmiş yokken istatistik gösterecek veri yoktur: menüde gizlenir.
	shell.get_nav_button("stats").visible = not state.history.is_empty()
	shell.select_nav("overview")
	shell.nav_selected.connect(_on_nav)
	next_day_button = ActionButton.make(Texts.t("cc.next_day"), ActionButton.Kind.SECONDARY, "next_day")
	next_day_button.activated.connect(_on_next_day)
	shell.top_actions.add_child(next_day_button)


func _build_overview() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.content.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XL))
	scroll.add_child(column)
	_build_suspended_card(column)
	_build_next_card(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	column.add_child(row)
	for item in [["ready", "check", UiTokens.ACCENT, "hangar_ready"], ["maintenance", "maintenance", UiTokens.WARNING, "maintenance"],
			["supply", "supply", UiTokens.INFO, "market"], ["hangar", "hangar", UiTokens.TEXT_PRIMARY, "hangar"]]:
		var card: PanelContainer = KpiCard.new()
		card.setup(Texts.t("cc.kpi_" + item[0]), item[1], item[2])
		card.chosen.connect(_on_nav.bind(item[3]))
		row.add_child(card)
		kpis[item[0]] = card
	var panels := HBoxContainer.new()
	panels.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	column.add_child(panels)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	panels.add_child(left)
	fleet_list = _panel(left, Texts.t("cc.fleet_title"), Texts.t("cc.fleet_all"), "hangar", 1.0)
	depot_list = GridContainer.new()   # GridContainer: çocuklarını sütunlara dizer; 14 mühimmat tek sütunda çok uzar
	depot_list.columns = 2
	depot_list.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_L))
	depot_list.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_S))
	_panel(left, Texts.t("cc.depot_title"), Texts.t("cc.depot_order"), "munitions", 1.0).add_child(depot_list)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 1.15
	side.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	panels.add_child(side)
	maintenance_list = _panel(side, Texts.t("cc.maint_title"), Texts.t("logistics.cc_link"), "maintenance", 1.0)
	history_list = _panel(side, Texts.t("cc.history_title"), Texts.t("cc.history_all"), "history", 1.0)


## Askıdaki görev kartı (SAVE-02): özet, Göreve Devam Et ve Görevi Bırak. Askıda görev yoksa gizlidir.
func _build_suspended_card(parent: Control) -> void:
	suspended_card = PanelContainer.new()
	suspended_card.theme_type_variation = "KitSurface"
	parent.add_child(suspended_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	suspended_card.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	row.add_child(texts)
	var caption := Label.new()
	caption.theme_type_variation = "KitCaption"
	caption.add_theme_color_override("font_color", UiTokens.WARNING)
	caption.text = Texts.t("save.card_title")
	texts.add_child(caption)
	suspended_title = Label.new()
	suspended_title.theme_type_variation = "KitPanelTitle"
	texts.add_child(suspended_title)
	suspended_detail = Label.new()
	suspended_detail.theme_type_variation = "KitMuted"
	suspended_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(suspended_detail)
	abandon_button = ActionButton.make(Texts.t("hud.abandon"), ActionButton.Kind.SECONDARY, "danger")
	abandon_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	abandon_button.activated.connect(func(): abandon_dialog.ask(Texts.t("hud.abandon"), Texts.t("hud.abandon_confirm"),
		Texts.t("hud.abandon_ok"), Texts.t("menu.new_game_cancel")))
	row.add_child(abandon_button)
	resume_button = ActionButton.make(Texts.t("save.resume"), ActionButton.Kind.PRIMARY, "play")
	resume_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resume_button.activated.connect(func(): SceneFlow.resume_mission(get_tree(), catalog, suspended["data"]))
	row.add_child(resume_button)


## Sıradaki görev kartı (§144): açık olan, henüz puanı olmayan ilk görev; tek düğmeyle hazırlığa geçilir.
func _build_next_card(parent: Control) -> void:
	next_card = PanelContainer.new()
	next_card.theme_type_variation = "KitSurface"
	parent.add_child(next_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	next_card.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	row.add_child(texts)
	var caption := Label.new()
	caption.theme_type_variation = "KitCaption"
	caption.add_theme_color_override("font_color", UiTokens.ACCENT)
	caption.text = Texts.t("cc.next_title")
	texts.add_child(caption)
	next_title = Label.new()
	next_title.theme_type_variation = "KitPanelTitle"
	texts.add_child(next_title)
	next_detail = Label.new()
	next_detail.theme_type_variation = "KitMuted"
	next_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(next_detail)
	next_prepare = ActionButton.make(Texts.t("mission_center.prepare"), ActionButton.Kind.PRIMARY, "play")
	next_prepare.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_prepare.activated.connect(func(): SceneFlow.go_to_preparation(get_tree(), catalog, next_mission_id))
	row.add_child(next_prepare)


## Askıda görev varken yeni görev başlatılamaz; kart o zaman gösterilmez.
func _fill_next(suspended_now: bool) -> void:
	next_mission_id = ""
	for mission in catalog.get_scored_missions():
		var id := str(mission["id"])
		if not state.best_scores.has(id) and catalog.mission_requirement(id, state.best_scores, state) == "":
			next_mission_id = id
			break
	next_card.visible = next_mission_id != "" and not suspended_now
	if next_mission_id == "":
		return
	var next: Dictionary = catalog.get_mission(next_mission_id)
	next_title.text = str(next["display_name"])
	next_detail.text = str(next.get("description", "")).get_slice("\n", 0)


## Görev içindeki "Görevi Bırak" ile aynı kural; sonuç ekranı açılır.
func _on_abandon_confirmed() -> void:
	var outcome: Dictionary = SuspendedMission.abandon(catalog)
	if outcome.is_empty():
		suspended = SuspendedMission.check(catalog)
		refresh()
		return
	SceneFlow.go_to_results(get_tree(), outcome["result"], catalog, outcome["loadout"], outcome["weather_id"])


## Başlıklı yüzey paneli; sağ üstte isteğe bağlı "… gör ›" bağlantısı. İçerik kutusunu döndürür.
func _panel(parent: Control, title: String, link_text: String, link_target: String, ratio: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # içerik kadar; boş sütuna büyük alan ayrılmaz
	panel.size_flags_stretch_ratio = ratio
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	panel.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var label := Label.new()
	label.theme_type_variation = "KitPanelTitle"
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	if link_text != "":
		var link := Button.new()
		link.theme_type_variation = "KitLink"
		link.text = link_text
		link.icon = UiIcons.texture("forward", Color.WHITE, 16)
		link.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		link.pressed.connect(_on_nav.bind(link_target))
		head.add_child(link)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(body)
	return body


# --- Güncelleme --------------------------------------------------------------------------------------------------

## Bütün görünür değerler aynı kayıt anlık görüntüsünden yeniden yazılır.
func refresh() -> void:
	var resumable: bool = suspended.get("status", "none") == "ok"
	suspended_card.visible = resumable
	if resumable:
		var card: Dictionary = SuspendedMission.describe(suspended["data"], catalog)
		suspended_title.text = card["title"]
		suspended_detail.text = card["detail"]
	next_day_button.set_blocked(SuspendedMission.block_reason())
	_fill_next(resumable)
	var limit := int(catalog.settings["fleet_settings"]["max_aircraft"])
	var ready: Array = state.aircraft.filter(func(e): return int(e["repair_days"]) <= 0)
	var repairing: Array = state.aircraft.filter(func(e): return int(e["repair_days"]) > 0)
	var used: int = state.aircraft.size() + state.deliveries.size()
	shell.set_status("day", Texts.t("cc.day"), str(state.day))
	shell.set_status("credits", Texts.t("cc.credits"), UiFormat.group_digits(state.credits), UiTokens.WARNING)
	kpis["ready"].set_value(str(ready.size()), Texts.t("cc.kpi_ready_sub" if not ready.is_empty() else "cc.kpi_none_ready"))
	var soonest_repair := _min_value(repairing, "repair_days")
	kpis["maintenance"].set_value(str(repairing.size()), Texts.t("cc.kpi_maintenance_sub", [soonest_repair])
		if soonest_repair > 0 else Texts.t("cc.kpi_no_maintenance"))
	var soonest_delivery := _min_value(state.deliveries, "days_left")
	kpis["supply"].set_value(str(state.deliveries.size()), Texts.t("cc.kpi_supply_sub", [soonest_delivery])
		if soonest_delivery > 0 else Texts.t("cc.kpi_no_supply"))
	kpis["hangar"].set_value("%d/%d" % [used, limit], Texts.t("cc.kpi_hangar_sub"))
	kpis["hangar"].set_capacity(used, limit)
	_fill_fleet(ready, repairing)
	_fill_depot()
	_fill_maintenance(repairing)
	_fill_history()


func _min_value(entries: Array, key: String) -> int:
	var best := 0
	for entry in entries:
		var value := int(entry.get(key, 0))
		if value > 0 and (best == 0 or value < best):
			best = value
	return best


## Filo özeti: katalog sırasıyla tip başına toplam ve durum sayıları (hazır, bakımda, yolda).
func _fill_fleet(ready: Array, repairing: Array) -> void:
	_clear(fleet_list)
	var shown := 0
	for type in catalog.get_all_aircraft():
		var id := str(type["id"])
		var ready_count: int = ready.filter(func(e): return e["type_id"] == id).size()
		var repair_count: int = repairing.filter(func(e): return e["type_id"] == id).size()
		var supply_count: int = state.deliveries.filter(func(d): return str(d.get("type_id", "")) == id).size()
		if ready_count + repair_count + supply_count == 0:
			continue
		shown += 1
		var row := _row(fleet_list, "aircraft", str(type["display_name"]), Texts.t("cc.fleet_count", [ready_count + repair_count]))
		row.set_meta("type_id", id)
		for item in [[ready_count, StatusChip.Kind.READY, "cc.fleet_ready"], [repair_count, StatusChip.Kind.MAINTENANCE, "cc.fleet_repair"],
				[supply_count, StatusChip.Kind.SUPPLY, "cc.fleet_supply"]]:
			if item[0] > 0:
				row.add_child(StatusChip.make(item[1], Texts.t(item[2], [item[0]])))
	if shown == 0:
		_empty(fleet_list, "cc.fleet_empty_title", "cc.fleet_empty", "aircraft", "neutral")


## Mühimmat deposu (KURALLAR §72): filonun kullanabildiği mühimmatlar katalog sırasıyla; depodaki / üst sınır ve yoldaki adet.
func _fill_depot() -> void:
	_clear(depot_list)
	for id in FleetRules.relevant_munition_ids(state, catalog):
		var munition: Dictionary = catalog.get_munition(id)
		var row := _row(depot_list, "mission", str(munition["display_name"]),
			Texts.t("cc.depot_count", [state.get_stock(id), int(munition["supply"]["max_stock"])]))
		row.set_meta("munition_id", id)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var coming := FleetRules.pending_stock(state, id)
		if state.get_stock(id) == 0:
			row.add_child(StatusChip.make(StatusChip.Kind.WARNING, Texts.t("cc.depot_empty")))
		if coming > 0:
			row.add_child(StatusChip.make(StatusChip.Kind.SUPPLY, Texts.t("cc.fleet_supply", [coming])))


## Bakımdaki uçaklar (kalan gün) ve tedarik hattı (teslime kalan gün). İkisi de boşsa olumlu boş durum.
func _fill_maintenance(repairing: Array) -> void:
	_clear(maintenance_list)
	var sorted := repairing.duplicate()
	sorted.sort_custom(func(a, b): return int(a["repair_days"]) < int(b["repair_days"]))
	for entry in sorted:
		var type: Dictionary = catalog.get_aircraft(str(entry["type_id"]))
		var max_hp := int(type.get("game_stats", {}).get("hp", 0))
		var row := _row(maintenance_list, "maintenance", str(entry["name"]),
			"%s · %d/%d" % [str(type.get("display_name", "")), int(entry["hp"]), max_hp])
		row.add_child(StatusChip.make(StatusChip.Kind.MAINTENANCE, Texts.t("cc.maint_days", [int(entry["repair_days"])])))
	var deliveries: Array = state.deliveries.duplicate()
	deliveries.sort_custom(func(a, b): return int(a["days_left"]) < int(b["days_left"]))
	for delivery in deliveries:
		var type: Dictionary = catalog.get_aircraft(str(delivery.get("type_id", "")))
		var row := _row(maintenance_list, "supply", Texts.t("cc.supply_row",
			[str(type.get("display_name", Texts.t("cc.supply_unknown")))]), "")
		row.add_child(StatusChip.make(StatusChip.Kind.SUPPLY, Texts.t("cc.maint_days", [int(delivery["days_left"])])))
	if repairing.is_empty() and deliveries.is_empty():
		_empty(maintenance_list, "cc.maint_empty_title", "cc.maint_empty", "check", "positive")


## Son görevler (en yeni önce). Görev yoksa boş durum ve görev hazırlığına yönlendirme.
func _fill_history() -> void:
	_clear(history_list)
	if state.history.is_empty():
		var empty: VBoxContainer = _empty(history_list, "cc.history_empty_title", "cc.history_empty", "history", "neutral",
			"cc.history_empty_action")
		empty.action.connect(_on_nav.bind("missions"))
		return
	for i in range(state.history.size() - 1, maxi(-1, state.history.size() - 1 - HISTORY_ROWS), -1):
		var item: Dictionary = state.history[i]
		var mission: Dictionary = catalog.get_mission(str(item.get("mission_id", "")))
		var success := bool(item.get("success", false))
		var row := _row(history_list, "mission", str(mission.get("display_name", item.get("mission_id", "?"))),
			Texts.t("cc.history_row", [int(item.get("day", 0)), str(item.get("aircraft_name", "?"))]))
		var score := Label.new()
		score.theme_type_variation = "KitMuted"
		score.text = Texts.t("cc.history_score", [int(item.get("score", 0))])
		row.add_child(score)
		row.add_child(StatusChip.make(StatusChip.Kind.SUCCESS if success else StatusChip.Kind.FAILED,
			Texts.t("cc.history_success" if success else "cc.history_failed")))


## Liste satırı: ikon, başlık ve alt satır; sağa durum etiketleri eklenir.
func _row(parent: Control, icon_name: String, title: String, subtitle: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	parent.add_child(row)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(icon_name, UiTokens.TEXT_MUTED, 20)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var head := Label.new()
	head.theme_type_variation = "KitBody"
	head.text = title
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.tooltip_text = title
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	texts.add_child(head)
	if subtitle != "":
		var sub := Label.new()
		sub.theme_type_variation = "KitMuted"
		sub.text = subtitle
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		texts.add_child(sub)
	return row


func _empty(parent: Control, title_key: String, message_key: String, icon_name: String, tone: String,
		action_key := "") -> VBoxContainer:
	var empty: VBoxContainer = EmptyState.new()
	parent.add_child(empty)
	empty.setup(Texts.t(title_key), Texts.t(message_key), icon_name, Texts.t(action_key) if action_key != "" else "", tone)
	return empty


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


# --- Eylemler ----------------------------------------------------------------------------------------------------

## Gün bir kez ilerler (düğme kilidi + kural komutu); bütün paneller aynı kayıttan yenilenir.
func _on_next_day() -> void:
	if SuspendedMission.block_reason() != "":
		return
	last_report = DayReport.advance(state, catalog)
	refresh()
	toast.show_message(last_report, Toast.Kind.INFO, 4.0)


func _on_nav(id: String) -> void:
	if id == "hangar_ready":
		SceneFlow.go_to_hangar(get_tree(), catalog, "", "ready")
		return
	if id == "munitions":
		SceneFlow.go_to_logistics(get_tree(), catalog, "munitions")
		return
	for item in NAV:
		if item["id"] != id:
			continue
		if item.has("hangar"):
			SceneFlow.go_to_hangar(get_tree(), catalog, "", item["hangar"])
		elif item.has("logistics"):
			SceneFlow.go_to_logistics(get_tree(), catalog, item["logistics"])
		elif item.has("records"):
			SceneFlow.go_to_records(get_tree(), catalog, item["records"])
		elif id == "missions":
			SceneFlow.go_to_mission_center(get_tree(), catalog)
		elif id == "settings":
			settings_panel.open()
		return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not settings_panel.visible:   # açık katman kendi Esc'ini işler
		get_viewport().set_input_as_handled()
		SceneFlow.go_to_menu(get_tree())


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup(ErrorOverlay.data_title(), messages)
	add_child(overlay)
