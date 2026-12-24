extends Control
## Tedarik ve Bakım (UI/UX v2.0 §20–21, UI-09): iki sekme.
## - Tedarik: katalogdaki bütün uçak tipleri kart olarak (oyunun modelinden çizilen görsel, fiyat, teslim süresi,
##   filodaki/yoldaki sayı); seçili tipin ayrıntısı, sipariş özeti ve tek birincil eylem "Sipariş Ver"; yoldaki uçaklar.
## - Bakım: bakımdaki uçaklar (görsel, ad, model, gövde, kalan gün). Tamir düğmesi/ücreti yoktur: bakım üs günüyle ilerler.
## Kurallar FleetRules'tan okunur (filo sınırı yoldakilerle, kredi, fiyat, teslim süresi); ekran kendi değerini üretmez.
## Kaydı yalnız iki komut değiştirir: Sipariş Ver (FleetRules.order_aircraft) ve Sonraki Gün (DayReport.advance).

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const CareerRules := preload("res://scripts/systems/career_rules.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const InfoCard := preload("res://scripts/ui/info_card.gd")
const DayReport := preload("res://scripts/ui/day_report.gd")
const SuspendedMission := preload("res://scripts/core/suspended_mission.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const AircraftThumbnails := preload("res://scripts/view3d/aircraft_thumbnails.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const MainNav := preload("res://scripts/ui/kit/main_nav.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const SelectableCard := preload("res://scripts/ui/kit/components/selectable_card.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")
const KpiCard := preload("res://scripts/ui/kit/components/kpi_card.gd")
const EmptyState := preload("res://scripts/ui/kit/components/empty_state.gd")
const Toast := preload("res://scripts/ui/kit/components/toast.gd")

const TABS := ["market", "munitions", "maintenance"]
const CARD_WIDTH := 300.0       # 1080p referans: sütun sayısı bu genişliğe göre hesaplanır
const ROW_THUMB := Vector2(150, 88)

## SceneFlow verir: katalog, açılacak sekme ve başta seçili uçak tipi.
var catalog: RefCounted = null
var tab_id := "market"
var type_id := ""

var state: RefCounted
var shell: Control
var next_day_button: Button
var tab_buttons := {}           # market / munitions / maintenance -> Button
var pages := {}                 # market / munitions / maintenance -> Control
var cards := {}                 # type_id -> SelectableCard (katalog sırasıyla)
var munition_id := ""           # mühimmat sekmesinde seçili mühimmat (KURALLAR §72)
var munition_cards := {}        # munition_id -> SelectableCard
var munition_grid: GridContainer
var munition_name_label: Label
var munition_summary_label: Label
var munition_chips: HBoxContainer
var munition_stats_grid: GridContainer
var carriers_label: Label   # bu mühimmatı taşıyan uçaklar
var loadout_label: Label    # seçili uçak tipinin taşıyabildiği mühimmatlar
var munition_order_grid: GridContainer
var munition_reason_label: Label
var munition_order_button: Button
var munition_delivery_list: VBoxContainer
var card_grid: GridContainer
var name_label: Label
var summary_label: Label
var fleet_chips: HBoxContainer
var stats_grid: GridContainer
var order_grid: GridContainer
var reason_label: Label
var info_button: Button
var order_button: Button
var delivery_list: VBoxContainer
var instant_delivery := false   # askıda hangardan uçulan görev var: sipariş anında teslim edilir (KURALLAR §176)
var maintenance_list: VBoxContainer
var maintenance_kpis := {}      # count / soonest / rate -> KpiCard
var toast: PanelContainer
var thumbnails: Node
var last_report := ""

var _info_card: AcceptDialog
var _scroll: ScrollContainer
var _munition_scroll: ScrollContainer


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
	instant_delivery = SuspendedMission.supplies_now(catalog)
	state = SaveService.load_or_create(catalog)["state"]
	if not TABS.has(tab_id):
		tab_id = "market"
	if catalog.get_aircraft(type_id).is_empty():
		type_id = str(catalog.settings["fleet_settings"]["aircraft_id"])
	if catalog.get_munition(munition_id).is_empty():
		munition_id = str(catalog.get_all_munitions()[0]["id"])
	_build()
	_info_card = InfoCard.new()
	add_child(_info_card)
	toast = Toast.new()
	add_child(toast)
	thumbnails = AircraftThumbnails.new()
	thumbnails.rendered.connect(_on_thumbnail)
	add_child(thumbnails)
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	refresh()
	set_tab(tab_id)
	var first: Control = tab_buttons[tab_id]   # klavye odağı (UX-15)
	if tab_id == "market":
		first = cards[type_id]
	elif tab_id == "munitions":
		first = munition_cards[munition_id]
	first.grab_focus.call_deferred()
	thumbnails.render(catalog.get_all_aircraft().map(func(a): return str(a["id"])), float(ViewSettings.read().get("model_scale", 1.0)))


# --- Kuruluş -----------------------------------------------------------------------------------------------------

func _build() -> void:
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title(Texts.t("cc.caption"), Texts.t("logistics.title"))
	shell.show_back(Texts.t("cc.back_to_cc"))
	MainNav.attach(shell, catalog, _nav_id(tab_id), not state.history.is_empty(), _on_nav_local)
	shell.back_requested.connect(_go_back)
	next_day_button = ActionButton.make(Texts.t("cc.next_day"), ActionButton.Kind.SECONDARY, "next_day")
	next_day_button.activated.connect(_on_next_day)
	shell.top_actions.add_child(next_day_button)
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
		button.icon = UiIcons.texture({"market": "market", "munitions": "mission", "maintenance": "maintenance"}[id], Color.WHITE, 18)
		button.custom_minimum_size = Vector2(UiTokens.px(200), UiTokens.px(44))
		button.pressed.connect(set_tab.bind(id))
		tabs.add_child(button)
		tab_buttons[id] = button
	pages["market"] = _build_market(column)
	pages["munitions"] = _build_munitions(column)
	pages["maintenance"] = _build_maintenance(column)


func _build_market(parent: Control) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	parent.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	left.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	row.add_child(left)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.resized.connect(_update_columns)
	left.add_child(_scroll)
	card_grid = GridContainer.new()
	card_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_M))
	card_grid.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_M))
	_scroll.add_child(card_grid)
	for type in catalog.get_all_aircraft():
		var id := str(type["id"])
		var card: PanelContainer = SelectableCard.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_grid.add_child(card)
		card.setup(str(type["display_name"]), "", AircraftThumbnails.cache.get(id), "aircraft", 130.0)
		card.set_meta("type_id", id)
		card.chosen.connect(select.bind(id))
		card.focus_entered.connect(select.bind(id))   # klavye oklarıyla gezinti seçer
		cards[id] = card
	delivery_list = _panel(left, Texts.t("logistics.deliveries"), 120.0)
	_build_order_details(row)
	return row


func _build_order_details(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(UiTokens.px(500), 0)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	panel.add_child(column)
	name_label = Label.new()
	name_label.theme_type_variation = "KitScreenTitle"
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(name_label)
	summary_label = Label.new()
	summary_label.theme_type_variation = "KitMuted"
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(summary_label)
	fleet_chips = HBoxContainer.new()
	fleet_chips.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(fleet_chips)
	stats_grid = _grid(column, Texts.t("hangar_v2.specs"))
	loadout_label = _wrapped(column, Texts.t("hangar_v2.loadout"), Texts.t("hangar_v2.loadout_tip"))
	order_grid = _grid(column, Texts.t("logistics.order_summary"))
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
	info_button.activated.connect(func(): _info_card.show_aircraft(catalog.get_aircraft(type_id)))
	actions.add_child(info_button)
	order_button = ActionButton.make(Texts.t("logistics.order"), ActionButton.Kind.PRIMARY, "credits")
	order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_button.activated.connect(_on_order)
	actions.add_child(order_button)


## Mühimmat sekmesi (KURALLAR §72): paket kartları, yoldaki paketler ve sipariş ayrıntısı.
func _build_munitions(parent: Control) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	parent.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	left.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	row.add_child(left)
	_munition_scroll = ScrollContainer.new()
	_munition_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_munition_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_munition_scroll.follow_focus = true
	_munition_scroll.resized.connect(_update_columns)
	left.add_child(_munition_scroll)
	munition_grid = GridContainer.new()
	munition_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	munition_grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_M))
	munition_grid.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_M))
	_munition_scroll.add_child(munition_grid)
	for munition in catalog.get_all_munitions():
		var id := str(munition["id"])
		var card: PanelContainer = SelectableCard.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		munition_grid.add_child(card)
		card.setup(str(munition["display_name"]), "", null, "mission", 0.0)
		card.set_meta("munition_id", id)
		card.chosen.connect(select_munition.bind(id))
		card.focus_entered.connect(select_munition.bind(id))
		munition_cards[id] = card
	munition_delivery_list = _panel(left, Texts.t("logistics.munition_deliveries"), 120.0)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(UiTokens.px(500), 0)
	row.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	panel.add_child(column)
	munition_name_label = Label.new()
	munition_name_label.theme_type_variation = "KitScreenTitle"
	munition_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(munition_name_label)
	munition_summary_label = Label.new()
	munition_summary_label.theme_type_variation = "KitMuted"
	munition_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(munition_summary_label)
	munition_chips = HBoxContainer.new()
	munition_chips.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(munition_chips)
	munition_stats_grid = _grid(column, Texts.t("hangar_v2.specs"))
	carriers_label = _wrapped(column, Texts.t("logistics.m_carriers"), Texts.t("logistics.m_carriers_tip"))
	munition_order_grid = _grid(column, Texts.t("logistics.order_summary"))
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(filler)
	munition_reason_label = Label.new()
	munition_reason_label.theme_type_variation = "KitMuted"
	munition_reason_label.add_theme_color_override("font_color", UiTokens.WARNING)
	munition_reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(munition_reason_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(actions)
	var info := ActionButton.make(Texts.t("hangar_v2.info"), ActionButton.Kind.SECONDARY, "info")
	info.activated.connect(func(): _info_card.show_munition(catalog.get_munition(munition_id)))
	actions.add_child(info)
	munition_order_button = ActionButton.make(Texts.t("logistics.order_pack"), ActionButton.Kind.PRIMARY, "credits")
	munition_order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	munition_order_button.activated.connect(_on_order_munitions)
	actions.add_child(munition_order_button)
	return row


func _build_maintenance(parent: Control) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	parent.add_child(page)
	var kpis := HBoxContainer.new()
	kpis.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	page.add_child(kpis)
	for item in [["count", "maintenance", UiTokens.WARNING], ["soonest", "calendar", UiTokens.ACCENT], ["rate", "next_day", UiTokens.INFO]]:
		var card: PanelContainer = KpiCard.new()
		card.focus_mode = Control.FOCUS_NONE        # bilgi kartı: tıklanınca bir yere gitmez
		card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		kpis.add_child(card)
		card.setup(Texts.t("logistics.kpi_" + item[0]), item[1], item[2])
		maintenance_kpis[item[0]] = card
	maintenance_list = _panel(page, Texts.t("logistics.maintenance_title"))
	maintenance_list.get_parent().get_parent().get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	return page


## Başlıklı yüzey paneli (kaydırılabilir gövde). Gövde kutusunu döndürür.
## body_height > 0: gövde bu yükseklikte (1080p referans) kaydırılır; 0: panel kalan alanı doldurur.
func _panel(parent: Control, title: String, body_height := 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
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
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = UiTokens.px(body_height)
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	scroll.add_child(body)
	return body


func _grid(parent: Control, caption_text: String) -> GridContainer:
	var caption := Label.new()
	caption.theme_type_variation = "KitCaption"
	caption.text = caption_text
	parent.add_child(caption)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_XL))
	grid.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_XS))
	parent.add_child(grid)
	return grid


## Başlıklı, satır kıran metin (uzun listeler için); başlığın ipucu açıklamayı taşır.
func _wrapped(parent: Control, caption_text: String, tip: String) -> Label:
	var caption := Label.new()
	caption.theme_type_variation = "KitCaption"
	caption.text = caption_text
	caption.tooltip_text = tip
	caption.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(caption)
	var label := Label.new()
	label.theme_type_variation = "KitBody"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _update_columns() -> void:
	var gap := UiTokens.px(UiTokens.SPACE_M)
	card_grid.columns = maxi(1, int((_scroll.size.x + gap) / (UiTokens.px(CARD_WIDTH) + gap)))
	munition_grid.columns = maxi(1, int((_munition_scroll.size.x + gap) / (UiTokens.px(CARD_WIDTH) + gap)))


# --- Güncelleme --------------------------------------------------------------------------------------------------

func limit() -> int:
	return int(catalog.settings["fleet_settings"]["max_aircraft"])


## Hangar doluluğu kurallardaki gibi: filodakiler + yoldakiler.
func used_slots() -> int:
	return state.aircraft.size() + state.deliveries.size()


## Bütün görünür değerler aynı kayıt anlık görüntüsünden yeniden yazılır.
func refresh() -> void:
	next_day_button.set_blocked(SuspendedMission.block_reason())
	shell.set_status("day", Texts.t("cc.day"), str(state.day))
	shell.set_status("credits", Texts.t("cc.credits"), UiFormat.group_digits(state.credits), UiTokens.WARNING)
	shell.set_status("hangar", Texts.t("logistics.status_hangar"), "%d/%d" % [used_slots(), limit()],
		UiTokens.WARNING if used_slots() >= limit() else UiTokens.TEXT_PRIMARY)
	var repairing := _repairing()
	tab_buttons["market"].text = Texts.t("logistics.tab_market", [state.deliveries.size()])
	tab_buttons["munitions"].text = Texts.t("logistics.tab_munitions", [state.munition_deliveries.size()])
	tab_buttons["maintenance"].text = Texts.t("logistics.tab_maintenance", [repairing.size()])
	var days := int(catalog.settings["fleet_settings"]["replacement_days"])
	for id in cards:
		var type: Dictionary = catalog.get_aircraft(id)
		var card: PanelContainer = cards[id]
		card.setup(str(type["display_name"]), Texts.t("logistics.card_price", [UiFormat.group_digits(int(type["price"])), days]),
			AircraftThumbnails.cache.get(id), "aircraft", 130.0)
		for child in card.footer.get_children():
			card.footer.remove_child(child)
			child.queue_free()
		var owned := _owned(id)
		var coming := _coming(id)
		if owned > 0:
			card.add_footer(StatusChip.make(StatusChip.Kind.NEUTRAL, Texts.t("logistics.chip_owned", [owned]), "hangar"))
		if coming > 0:
			card.add_footer(StatusChip.make(StatusChip.Kind.SUPPLY, Texts.t("logistics.chip_coming", [coming])))
	for id in munition_cards:
		var card: PanelContainer = munition_cards[id]
		card.setup(str(catalog.get_munition(id)["display_name"]), _pack_text(id), null, "mission", 0.0)
		for child in card.footer.get_children():
			card.footer.remove_child(child)
			child.queue_free()
		for chip in _depot_chips(id):
			card.add_footer(chip)
	_fill_deliveries()
	_fill_munition_deliveries()
	_fill_maintenance(repairing)
	select(type_id)
	select_munition(munition_id)


## Kart alt başlığı: "2'li paket · 40 kredi · 1 gün".
func _pack_text(id: String) -> String:
	var supply: Dictionary = catalog.get_munition(id)["supply"]
	return Texts.t("logistics.munition_pack", [int(supply["pack_size"]), UiFormat.group_digits(int(supply["pack_price"])), int(supply["delivery_days"])])


## Depo etiketleri: "DEPODA n/üst sınır" ve varsa "YOLDA n".
func _depot_chips(id: String) -> Array:
	var chips: Array = [StatusChip.make(StatusChip.Kind.NEUTRAL,
		Texts.t("logistics.chip_depot", [state.get_stock(id), int(catalog.get_munition(id)["supply"]["max_stock"])]), "hangar")]
	var coming := FleetRules.pending_stock(state, id)
	if coming > 0:
		chips.append(StatusChip.make(StatusChip.Kind.SUPPLY, Texts.t("logistics.chip_coming", [coming])))
	return chips


func _owned(id: String) -> int:
	return state.aircraft.filter(func(e): return str(e["type_id"]) == id).size()


func _coming(id: String) -> int:
	return state.deliveries.filter(func(d): return str(d.get("type_id", "")) == id).size()


func _repairing() -> Array:
	var list: Array = state.aircraft.filter(func(e): return int(e["repair_days"]) > 0)
	list.sort_custom(func(a, b): return int(a["repair_days"]) < int(b["repair_days"]))
	return list


## Seçili tip: kart vurgusu, ayrıntı, sipariş özeti ve birincil eylemin durumu. Kayıt değişmez.
func select(id: String) -> void:
	if catalog.get_aircraft(id).is_empty():
		return
	type_id = id
	for key in cards:
		cards[key].set_selected(key == id)
	var type: Dictionary = catalog.get_aircraft(id)
	name_label.text = str(type["display_name"])
	summary_label.text = str(type.get("info_card", {}).get("summary", ""))
	summary_label.visible = summary_label.text != ""
	_clear(fleet_chips)
	var owned := _owned(id)
	var coming := _coming(id)
	fleet_chips.add_child(StatusChip.make(StatusChip.Kind.NEUTRAL, Texts.t("logistics.chip_owned", [owned]), "hangar"))
	if coming > 0:
		fleet_chips.add_child(StatusChip.make(StatusChip.Kind.SUPPLY, Texts.t("logistics.chip_coming", [coming])))
	var stats: Dictionary = type["game_stats"]
	var stat_rows := [
		[Texts.t("hangar_v2.hull"), str(int(stats["hp"]))],
		[Texts.t("hangar_v2.speed"), Texts.t("hangar_v2.speed_value", [UiFormat.group_digits(roundi(float(stats["move_speed"]) * float(type.get("instrument_display", {}).get("speed_scale", 1.0))))])],
		[Texts.t("hangar_v2.endurance"), Texts.t("hangar_v2.endurance_value",
			[roundi(float(stats["energy"]) / float(stats["energy_per_second"]) / 60.0)])],
		[Texts.t("hangar_v2.slots"), Texts.t("hangar_v2.slots_value", [int(stats["equipment_slots"])]) if int(stats["equipment_slots"]) > 0 else Texts.t("hangar_v2.slots_none")],
		[Texts.t("hangar_v2.camera"), UiFormat.reference_distance(float(type["sensors"]["camera_range"]))],
	]
	if float(stats.get("radar_signature", 1.0)) < 1.0:
		stat_rows.append([Texts.t("hangar_v2.signature"), Texts.t("hangar_v2.signature_value", [roundi(float(stats["radar_signature"]) * 100.0)])])
	_fill_grid(stats_grid, stat_rows)
	var slots := int(stats["equipment_slots"])
	var parts: PackedStringArray = []
	for munition_id in type.get("equipment_ids", []):
		var carried: Dictionary = catalog.get_munition(str(munition_id))
		var cost := int(carried.get("game_stats", {}).get("capacity_cost", 0))
		if cost > 0 and slots >= cost:
			parts.append(Texts.t("hangar_v2.loadout_item", [str(carried.get("display_name", munition_id)), slots / cost]))
	loadout_label.text = " · ".join(parts) if not parts.is_empty() else Texts.t("hangar_v2.loadout_none")
	var price := int(type["price"])
	var reason_id: String = FleetRules.order_block_reason(state, catalog, id)
	var after: int = state.credits - price
	_fill_grid(order_grid, [
		[Texts.t("logistics.price"), Texts.t("logistics.credits_value", [UiFormat.group_digits(price)])],
		[Texts.t("logistics.delivery"), Texts.t("logistics.delivery_now") if instant_delivery
			else Texts.t("logistics.days_value", [int(catalog.settings["fleet_settings"]["replacement_days"])])],
		[Texts.t("logistics.credits_after"), Texts.t("logistics.credits_value", [UiFormat.group_digits(after)]) if after >= 0 else "—"],
		[Texts.t("logistics.hangar_after"), "%d/%d" % [mini(used_slots() + 1, limit()) if reason_id != "full" else used_slots(), limit()]],
	])
	var reason := ""
	if reason_id == "locked":
		reason = Texts.t("logistics.blocked_level", [CareerRules.aircraft_level(catalog, id)])
	elif reason_id == "full":
		reason = Texts.t("base.order_full", [limit()])
	elif reason_id == "credits":
		reason = Texts.t("logistics.blocked_credits", [UiFormat.group_digits(price - state.credits)])
	order_button.set_blocked(reason)
	reason_label.text = reason
	reason_label.visible = reason != ""


## Mühimmat ayrıntısı: oyun değerleri, sipariş özeti ve engel nedeni (KURALLAR §72).
func select_munition(id: String) -> void:
	var munition: Dictionary = catalog.get_munition(id)
	if munition.is_empty():
		return
	munition_id = id
	for key in munition_cards:
		munition_cards[key].set_selected(key == id)
	munition_name_label.text = str(munition["display_name"])
	munition_summary_label.text = str(munition.get("info_card", {}).get("summary", ""))
	munition_summary_label.visible = munition_summary_label.text != ""
	_clear(munition_chips)
	for chip in _depot_chips(id):
		munition_chips.add_child(chip)
	var stats: Dictionary = munition["game_stats"]
	_fill_grid(munition_stats_grid, [
		[Texts.t("logistics.m_damage"), str(int(stats["damage"]))],
		[Texts.t("logistics.m_hit"), Texts.t("logistics.percent_value", [int(stats["base_hit_chance"])])],
		[Texts.t("logistics.m_range"), Texts.t("logistics.m_range_span", [UiFormat.reference_distance(float(stats["min_range"])), UiFormat.reference_distance(float(stats["range"]))])
			if int(stats["min_range"]) > 0 else UiFormat.reference_distance(float(stats["range"]))],
		[Texts.t("logistics.m_guidance"), Texts.t("logistics.m_guidance_" + str(stats["guidance"]))],
		[Texts.t("logistics.m_slots"), Texts.t("hangar_v2.slots_value", [int(stats["capacity_cost"])])],
		[Texts.t("logistics.m_unit_value"), Texts.t("logistics.credits_value", [UiFormat.group_digits(int(stats["credit_cost"]))])],
	])
	var carriers: PackedStringArray = []
	for other in catalog.get_all_aircraft():
		if (other.get("equipment_ids", []) as Array).has(id):
			carriers.append(str(other.get("display_name", other["id"])))
	carriers_label.text = " · ".join(carriers) if not carriers.is_empty() else Texts.t("logistics.m_carriers_none")
	var supply: Dictionary = munition["supply"]
	var price := int(supply["pack_price"])
	var reason_id: String = FleetRules.munition_block_reason(state, catalog, id)
	var after: int = state.credits - price
	var depot_after: int = state.get_stock(id) + FleetRules.pending_stock(state, id) + (int(supply["pack_size"]) if reason_id != "max" else 0)
	_fill_grid(munition_order_grid, [
		[Texts.t("logistics.price"), Texts.t("logistics.credits_value", [UiFormat.group_digits(price)])],
		[Texts.t("logistics.pack_size"), Texts.t("logistics.pack_size_value", [int(supply["pack_size"])])],
		[Texts.t("logistics.delivery"), Texts.t("logistics.delivery_now") if instant_delivery
			else Texts.t("logistics.days_value", [int(supply["delivery_days"])])],
		[Texts.t("logistics.credits_after"), Texts.t("logistics.credits_value", [UiFormat.group_digits(after)]) if after >= 0 else "—"],
		[Texts.t("logistics.depot_after"), Texts.t("logistics.depot_value", [depot_after, int(supply["max_stock"])])],
	])
	var reason := ""
	if reason_id == "max":
		reason = Texts.t("logistics.blocked_depot", [int(supply["max_stock"])])
	elif reason_id == "credits":
		reason = Texts.t("logistics.blocked_credits", [UiFormat.group_digits(price - state.credits)])
	munition_order_button.set_blocked(reason)
	munition_reason_label.text = reason
	munition_reason_label.visible = reason != ""


func get_order_value(label: String) -> String:
	return _grid_value(order_grid, label)


func get_munition_order_value(label: String) -> String:
	return _grid_value(munition_order_grid, label)


func get_stat(label: String) -> String:
	return _grid_value(stats_grid, label)


func _grid_value(grid: GridContainer, label: String) -> String:
	for i in range(0, grid.get_child_count() - 1, 2):
		if (grid.get_child(i) as Label).text == label:
			return (grid.get_child(i + 1) as Label).text
	return ""


func _fill_grid(grid: GridContainer, rows: Array) -> void:
	_clear(grid)
	for row in rows:
		var key := Label.new()
		key.theme_type_variation = "KitMuted"
		key.text = row[0]
		grid.add_child(key)
		var value := Label.new()
		value.theme_type_variation = "KitBody"
		value.text = row[1]
		grid.add_child(value)


## Yoldaki uçaklar: teslime en yakın önce. Yoksa kısa bir satır (büyük boş alan ayrılmaz).
func _fill_deliveries() -> void:
	_clear(delivery_list)
	var deliveries: Array = state.deliveries.duplicate()
	deliveries.sort_custom(func(a, b): return int(a["days_left"]) < int(b["days_left"]))
	for delivery in deliveries:
		var type: Dictionary = catalog.get_aircraft(str(delivery.get("type_id", "")))
		var row := _line(delivery_list, "supply", str(type.get("display_name", Texts.t("cc.supply_unknown"))))
		row.add_child(StatusChip.make(StatusChip.Kind.SUPPLY, Texts.t("cc.maint_days", [int(delivery["days_left"])])))
	if deliveries.is_empty():
		var none := Label.new()
		none.theme_type_variation = "KitMuted"
		none.text = Texts.t("logistics.no_deliveries")
		delivery_list.add_child(none)


## Yoldaki mühimmat paketleri: teslime en yakın önce.
func _fill_munition_deliveries() -> void:
	_clear(munition_delivery_list)
	var deliveries: Array = state.munition_deliveries.duplicate()
	deliveries.sort_custom(func(a, b): return int(a["days_left"]) < int(b["days_left"]))
	for delivery in deliveries:
		var name := str(catalog.get_munition(str(delivery["munition_id"])).get("display_name", delivery["munition_id"]))
		var row := _line(munition_delivery_list, "supply", Texts.t("result.munition_row", [name, int(delivery["count"])]))
		row.add_child(StatusChip.make(StatusChip.Kind.SUPPLY, Texts.t("cc.maint_days", [int(delivery["days_left"])])))
	if deliveries.is_empty():
		var none := Label.new()
		none.theme_type_variation = "KitMuted"
		none.text = Texts.t("logistics.no_munition_deliveries")
		munition_delivery_list.add_child(none)


## Bakımdaki uçaklar: kalan güne göre. Yalnız kalan gün gösterilir (başlangıç süresi kayıtta yok: yüzde üretilmez).
func _fill_maintenance(repairing: Array) -> void:
	_clear(maintenance_list)
	var soonest := 0 if repairing.is_empty() else int(repairing[0]["repair_days"])
	maintenance_kpis["count"].set_value(str(repairing.size()), Texts.t("logistics.kpi_count_sub", [state.aircraft.size()]))
	maintenance_kpis["soonest"].set_value(Texts.t("logistics.days_value", [soonest]) if soonest > 0 else "—",
		Texts.t("logistics.kpi_soonest_sub") if soonest > 0 else Texts.t("cc.kpi_no_maintenance"))
	maintenance_kpis["rate"].set_value(str(int(catalog.settings["fleet_settings"]["repair_hp_per_day"])), Texts.t("logistics.kpi_rate_sub"))
	if repairing.is_empty():
		var empty: VBoxContainer = EmptyState.new()
		maintenance_list.add_child(empty)
		empty.setup(Texts.t("cc.maint_empty_title"), Texts.t("logistics.maintenance_empty"), "check", Texts.t("logistics.to_hangar"), "positive")
		empty.action.connect(func(): SceneFlow.go_to_hangar(get_tree(), catalog, "", "all"))
		return
	for entry in repairing:
		_maintenance_row(entry)


func _maintenance_row(entry: Dictionary) -> void:
	var type: Dictionary = catalog.get_aircraft(str(entry["type_id"]))
	var max_hp := int(type.get("game_stats", {}).get("hp", 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	row.set_meta("uid", str(entry["uid"]))
	maintenance_list.add_child(row)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(UiTokens.px(ROW_THUMB.x), UiTokens.px(ROW_THUMB.y))
	var box := StyleBoxFlat.new()
	box.bg_color = UiTokens.BG_BASE
	box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS))
	frame.add_theme_stylebox_override("panel", box)
	row.add_child(frame)
	var thumb := TextureRect.new()
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.set_meta("type_id", str(entry["type_id"]))
	_set_row_thumb(thumb, AircraftThumbnails.cache.get(str(entry["type_id"])))
	frame.add_child(thumb)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.custom_minimum_size.x = UiTokens.px(220)
	row.add_child(texts)
	var title := Label.new()
	title.theme_type_variation = "KitPanelTitle"
	title.text = str(entry["name"])
	texts.add_child(title)
	var model := Label.new()
	model.theme_type_variation = "KitMuted"
	model.text = str(type.get("display_name", entry["type_id"]))
	texts.add_child(model)
	var hull: VBoxContainer = StatBar.new()
	hull.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hull.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hull)
	hull.setup(Texts.t("hangar_v2.hull"))
	hull.fill_color = UiTokens.WARNING
	hull.set_values(int(entry["hp"]), max_hp)
	var chip := StatusChip.make(StatusChip.Kind.MAINTENANCE, Texts.t("logistics.repair_days", [int(entry["repair_days"])]))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chip)
	var link := Button.new()
	link.theme_type_variation = "KitLink"
	link.text = Texts.t("logistics.show_in_hangar")
	link.icon = UiIcons.texture("forward", Color.WHITE, 16)
	link.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	link.pressed.connect(func(): SceneFlow.go_to_hangar(get_tree(), catalog, str(entry["uid"]), "maintenance"))
	row.add_child(link)


func _set_row_thumb(thumb: TextureRect, texture: Texture2D) -> void:
	thumb.texture = texture if texture != null else UiIcons.texture("aircraft", UiTokens.SURFACE_BORDER.lightened(0.2), 40)
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if texture != null else TextureRect.STRETCH_KEEP_CENTERED


func _line(parent: Control, icon_name: String, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	parent.add_child(row)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(icon_name, UiTokens.TEXT_MUTED, 20)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = "KitBody"
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _on_thumbnail(id: String, texture: Texture2D) -> void:
	if cards.has(id):
		cards[id].set_thumbnail(texture)
	for row in maintenance_list.get_children():
		if row.has_meta("uid"):
			var thumb: TextureRect = row.get_child(0).get_child(0)
			if thumb.get_meta("type_id") == id:
				_set_row_thumb(thumb, texture)


func set_tab(id: String) -> void:
	if not TABS.has(id):
		return
	tab_id = id
	if shell != null:
		shell.select_nav(_nav_id(id))
	tab_buttons[id].set_pressed_no_signal(true)
	for key in pages:
		pages[key].visible = key == id


# --- Eylemler ----------------------------------------------------------------------------------------------------

## Sipariş: kural komutu güncel kayıtla yeniden doğrular (filo sınırı, kredi); düğme kilidi çift tıklamayı tek eyleme indirir.
func _on_order() -> void:
	var model_name := str(catalog.get_aircraft(type_id)["display_name"])
	var now := _supplies_now()   # askıda görev varken sipariş anında teslim edilir (KURALLAR §176)
	if not FleetRules.order_aircraft(state, catalog, type_id, now):
		refresh()
		toast.show_message(order_button.get_block_reason(), Toast.Kind.WARNING, 3.0)
		return
	SaveService.save(state)
	refresh()
	toast.show_message(Texts.t("logistics.aircraft_delivered", [model_name]) if now
		else Texts.t("base.order_done", [model_name, int(catalog.settings["fleet_settings"]["replacement_days"])]), Toast.Kind.SUCCESS, 4.0)


## Mühimmat paketi siparişi: kural komutu güncel kayıtla doğrular (üst sınır, kredi).
func _on_order_munitions() -> void:
	var munition: Dictionary = catalog.get_munition(munition_id)
	var now := _supplies_now()
	if not FleetRules.order_munitions(state, catalog, munition_id, now):
		refresh()
		toast.show_message(munition_order_button.get_block_reason(), Toast.Kind.WARNING, 3.0)
		return
	SaveService.save(state)
	refresh()
	toast.show_message(Texts.t("logistics.pack_delivered", [str(munition["display_name"]), int(munition["supply"]["pack_size"])]) if now
		else Texts.t("logistics.pack_ordered", [str(munition["display_name"]), int(munition["supply"]["pack_size"]),
		int(munition["supply"]["delivery_days"])]), Toast.Kind.SUCCESS, 4.0)


## Askıda hangardan uçulan bir görev varsa sipariş anında teslim edilir; yoksa eski teslim listesi kapanır.
func _supplies_now() -> bool:
	var now: bool = SuspendedMission.supplies_now(catalog)
	instant_delivery = now
	if not now:
		FleetRules.clear_mission_supply(state)
	return now


## Gün bir kez ilerler (düğme kilidi + kural komutu); bakım ve tedarik aynı kayıttan yenilenir.
func _on_next_day() -> void:
	if SuspendedMission.block_reason() != "":
		return
	last_report = DayReport.advance(state, catalog)
	refresh()
	toast.show_message(last_report, Toast.Kind.INFO, 4.0)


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
	overlay.setup(ErrorOverlay.data_title(), messages)
	add_child(overlay)


# --- Yan menü (§143) ---------------------------------------------------------------------------------------------

## Mühimmat sekmesi menüde Tedarik altındadır.
func _nav_id(tab: String) -> String:
	return "maintenance" if tab == "maintenance" else "market"


## Bakım ve Tedarik bu ekranın sekmeleridir: sahne yeniden kurulmaz.
func _on_nav_local(id: String) -> bool:
	if id != "maintenance" and id != "market":
		return false
	set_tab(id)
	return true
