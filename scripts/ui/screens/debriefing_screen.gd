extends Control
## Görev Sonucu (UI/UX v2.0 §24.1, UI-08): yeni arayüzde görev bitince açılır. Büyük sonuç başlığı (metin + renk +
## ikon), 2–4 özet kartı (puan, süre, hedef, net kredi), ayrıntılar ve tek birincil eylem "Üsse Dön".
## Yalnızca görev sahnesinin verdiği sonuç sözlüğünü ve kaydı OKUR: ödül, hasar ve geçmiş görev sahnesinde bir kez
## işlenir (FleetRules.apply_mission_result); bu ekranı yeniden açmak hiçbir şeyi tekrar uygulamaz.
## Veri yoksa ilgili kart/satır gösterilmez (ör. hangarda olmayan uçakla oynanan görevde kredi kartı yok).

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const DayReport := preload("res://scripts/ui/day_report.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const KpiCard := preload("res://scripts/ui/kit/components/kpi_card.gd")

const CONTENT_WIDTH := 1180.0   # 1080p referans: geniş ekranda içerik ortada bu genişlikte kalır

## SceneFlow doldurur: sonuç sözlüğü ve görevin başlangıç bilgisi (catalog, loadout, weather_id).
var result: Dictionary = {}
var catalog: RefCounted = null
var loadout: Dictionary = {}
var weather_id := ""

var state: RefCounted
var shell: Control
var title_label: Label
var cards := {}                 # score / time / targets / credits -> KpiCard (yalnız gösterilenler)
var details: GridContainer
var to_base_button: Button
var retry_button: Button
var retry_uid := ""   # tekrar denemede uçacak uçak (yedek seçildiyse onun kimliği)
var prep_button: Button
var menu_button: Button
var block_label: Label


func _ready() -> void:
	WindowControls.ensure(get_tree())
	theme = UiThemeV2.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if catalog == null:
		catalog = CatalogLoader.new()
		catalog.load_all()
	Texts.load_locale(catalog.language)
	state = SaveService.load_or_create(catalog)["state"]   # yalnız okunur: gün, bakiye ve en iyi puan
	_build()
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	sfx.play("success" if is_success() else "failure")
	to_base_button.grab_focus.call_deferred()


func is_success() -> bool:
	return bool(result.get("success", false))


func fleet() -> Dictionary:
	return result.get("fleet", {})


# --- Kuruluş -----------------------------------------------------------------------------------------------------

func _build() -> void:
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title(Texts.t("cc.caption"), Texts.t("debrief.title"))
	shell.set_nav_visible(false)   # görev sonucu tek akıştır: üsse dönüş eylem çubuğundadır
	shell.set_status("day", Texts.t("cc.day"), str(state.day))
	shell.set_status("credits", Texts.t("cc.credits"), UiFormat.group_digits(state.credits), UiTokens.WARNING)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.content.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XL))
	center.add_child(column)
	# Genişlik: referans genişlik, ama dar ekranda içerik alanını aşmaz (yatay kaydırma yok).
	scroll.resized.connect(func():
		column.custom_minimum_size.x = minf(UiTokens.px(CONTENT_WIDTH), maxf(scroll.size.x - UiTokens.px(UiTokens.SPACE_L), 0.0)))
	_build_hero(column)
	_build_cards(column)
	_build_details(column)
	_build_actions()


## Büyük sonuç başlığı: renk tek başına bilgi taşımaz, ikon ve metin de değişir.
func _build_hero(parent: Control) -> void:
	var color := UiTokens.ACCENT if is_success() else (UiTokens.WARNING if _is_sortie_end() or _is_pause() else UiTokens.DANGER)   # ara verme başarısızlık değildir
	var hero := VBoxContainer.new()
	hero.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	parent.add_child(hero)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture("check" if is_success() else ("info" if _is_sortie_end() or _is_pause() else "danger"), color, 56)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	hero.add_child(icon)
	title_label = Label.new()
	title_label.theme_type_variation = "KitScreenTitle"
	title_label.text = Texts.t("result.success" if is_success() else ("result.paused" if _is_pause() else ("result.sortie_end" if _is_sortie_end() else "result.failed")))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_color", color)
	title_label.add_theme_font_size_override("font_size", UiTokens.px(52))
	hero.add_child(title_label)
	var heading := _mission_heading()
	if heading != "":
		_centered(hero, heading, "KitBody")
	var reason := str(result.get("reason", ""))
	if reason != "":
		_centered(hero, Texts.t("result.reason." + ("paused" if _is_pause() else reason)), "KitMuted")
	if _is_sortie_end():
		_centered(hero, Texts.t("result.reason.sortie_end"), "KitMuted")


## Bölge harekâtını bırakmak ara vermektir (KURALLAR §82): bölge durumu korunur, harekât sonra sürdürülür.
func _is_pause() -> bool:
	return str(result.get("reason", "")) == "abandoned" \
		and catalog.get_mission(str(result.get("mission_id", ""))).has("world_id")


## Bölge harekâtında uçağın düşmesi harekâtı bitirmez: yalnız sorti biter, vurulan hedefler kalıcıdır (§82).
## "Görev başarısız" yazmak yanıltır; başlık sortinin bittiğini söyler.
func _is_sortie_end() -> bool:
	return not is_success() and ["aircraft_lost", "energy_depleted"].has(str(result.get("reason", ""))) \
		and catalog.get_mission(str(result.get("mission_id", ""))).has("world_id")


func _mission_heading() -> String:
	var mission_id := str(result.get("mission_id", ""))
	if mission_id == "":
		return ""
	var heading := str(catalog.get_mission(mission_id).get("display_name", mission_id))
	var difficulty: Dictionary = catalog.get_difficulty(str(result.get("difficulty_id", "")))
	if not difficulty.is_empty():
		heading = Texts.t("result.mission_difficulty", [heading, difficulty["display_name"]])
	return heading


## Özet kartları: yalnız sonuçta gerçekten bulunan değerler (2–4 kart).
func _build_cards(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	parent.add_child(row)
	if result.has("score"):
		var best: Variant = state.best_scores.get(str(result.get("mission_id", "")))
		_card(row, "score", "debrief.card_score", "stats", UiTokens.ACCENT if is_success() else UiTokens.TEXT_PRIMARY,
			UiFormat.group_digits(int(result["score"])),
			Texts.t("debrief.best", [UiFormat.group_digits(int(best))]) if best != null else Texts.t("debrief.no_best"))
	if result.has("elapsed"):
		var total := int(result["elapsed"])
		_card(row, "time", "debrief.card_time", "calendar", UiTokens.TEXT_PRIMARY, Texts.t("debrief.time", [total / 60, total % 60]),
			Texts.t("debrief.energy_left", [int(result["energy_left"])]) if result.has("energy_left") else "")
	if result.has("targets_total"):
		var route: bool = catalog.get_mission(str(result.get("mission_id", ""))).has("route")
		var recon: bool = result.get("objective", "strike") == "recon"
		_card(row, "targets", "route.stops" if route else "debrief.card_detections" if recon else "debrief.card_targets", "mission", UiTokens.INFO,
			"%d/%d" % [int(result.get("targets_down", 0)), int(result["targets_total"])],
			Texts.t("raid.summary", [result["base_hp"], result["battery_ammo"]]) if result.has("base_hp") else "")
	var outcome := fleet()
	if not outcome.is_empty():
		var net := int(outcome["reward"]) - int(outcome["repair_cost"])
		_card(row, "credits", "debrief.card_credits", "credits", UiTokens.WARNING,
			("+" if net >= 0 else "−") + UiFormat.group_digits(absi(net)),
			Texts.t("debrief.balance", [UiFormat.group_digits(int(outcome["credits"]))]))


func _card(parent: Control, id: String, caption_key: String, icon_name: String, color: Color, value: String, sub: String) -> void:
	var card: PanelContainer = KpiCard.new()
	card.focus_mode = Control.FOCUS_NONE        # bilgi kartı: tıklanınca bir yere gitmez
	card.mouse_default_cursor_shape = Control.CURSOR_ARROW
	parent.add_child(card)
	card.setup(Texts.t(caption_key), icon_name, color)
	card.set_value(value, sub)
	cards[id] = card


## Ayrıntılar: hava aracı ve durumu, gövde, ekipman, diğer uçaklar, tedarik, kredi dökümü, seed.
func _build_details(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "KitSurface"
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	panel.add_child(column)
	var title := Label.new()
	title.theme_type_variation = "KitPanelTitle"
	title.text = Texts.t("debrief.details")
	column.add_child(title)
	details = GridContainer.new()
	details.columns = 2
	details.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_XL))
	details.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(details)
	var outcome := fleet()
	if not outcome.is_empty():
		var row := _detail(Texts.t("debrief.aircraft"), str(outcome["name"]))
		row.add_child(_fleet_chip(outcome))
		for other in outcome.get("others", []):
			var other_row := _detail(Texts.t("debrief.other_aircraft"), str(other["name"]))
			other_row.add_child(_fleet_chip(other))
	if result.has("aircraft_hp"):
		_detail(Texts.t("debrief.hull"), "%d/%d" % [int(result["aircraft_hp"]), int(result.get("aircraft_max_hp", 0))])
	_detail(Texts.t("debrief.munitions"), _munitions_text(result.get("munitions_used", {}), "result.none_used"))
	if not outcome.is_empty():
		# Depo muhasebesi (KURALLAR §72): dönen depoda kalır, yitirilen düşen uçakla gitti, sonra depodaki toplam.
		if outcome.has("munitions_returned"):
			_detail(Texts.t("debrief.returned"), _munitions_text(outcome["munitions_returned"], "result.none_returned"))
		if not (outcome.get("munitions_lost", {}) as Dictionary).is_empty():
			_detail(Texts.t("debrief.lost_munitions"), _munitions_text(outcome["munitions_lost"], "result.none_returned"))
		if outcome.has("munitions"):
			_detail(Texts.t("debrief.depot"), _munitions_text(outcome["munitions"], "result.depot_empty", true))
		if int(outcome["delivery_days"]) > 0:
			_detail(Texts.t("debrief.supply"), Texts.t("result.fleet_delivery", [outcome["delivery_days"]]))
		elif outcome["status"] == "lost":
			_detail(Texts.t("debrief.supply"), Texts.t("result.fleet_order_hint"))
		if not (outcome.get("emergency", {}) as Dictionary).is_empty():
			_detail(Texts.t("debrief.supply"), DayReport.emergency_text(outcome["emergency"], catalog))
		if outcome.has("bonus"):
			var extra := int(outcome["bonus"])
			_detail(Texts.t("debrief.bonus"), Texts.t("debrief.bonus_earned", [extra]) if extra > 0 else Texts.t("debrief.bonus_missed"))
		if is_success() and result.get("mission_id") == "basin_final":
			_detail(Texts.t("data.map.basin_03.name"), Texts.t("route.complete"))
			_detail(Texts.t("debrief.level_up"), Texts.t("route.career"))
		elif is_success() and result.get("mission_id") == "harbor_final":
			_detail(Texts.t("debrief.harbor"), Texts.t("debrief.harbor_done"))
			if outcome.has("level_up"):
				_detail(Texts.t("debrief.level_up"), Texts.t("debrief.harbor_level"))
				_detail(Texts.t("debrief.gift"), ", ".join(PackedStringArray(outcome["level_up"]["gifts"])))
		elif outcome.has("level_up"):
			_detail(Texts.t("debrief.level_up"), Texts.t("result.level_up", [int(outcome["level_up"]["level"]),
				", ".join(PackedStringArray(outcome["level_up"]["gifts"]))]))
		var pack: Dictionary = outcome.get("munition_delivery", {})
		if not pack.is_empty():
			_detail(Texts.t("debrief.supply"), Texts.t("result.pack_delivery",
				[str(catalog.get_munition(str(pack["munition_id"])).get("display_name", pack["munition_id"])), int(pack["count"]), int(pack["days"])]))
		_detail(Texts.t("debrief.credits"), Texts.t("debrief.credits_row", [_signed("+", int(outcome["reward"])), _signed("−", int(outcome["repair_cost"]))]))
	if result.has("seed"):
		var seed_row := _detail(Texts.t("debrief.seed"), str(result["seed"]))
		seed_row.get_child(0).theme_type_variation = "KitMuted"


## Mühimmat sayımı metni ("MAM-L ×2, MAM-C ×1"); boşsa `empty_key`. `with_zero` sıfır adetleri de yazar (depo listesi).
func _munitions_text(counts: Dictionary, empty_key: String, with_zero := false) -> String:
	var parts := PackedStringArray()
	for munition_id in counts:
		if int(counts[munition_id]) <= 0 and not with_zero:
			continue
		var name := str(catalog.get_munition(str(munition_id)).get("display_name", munition_id))
		parts.append(Texts.t("result.munition_row", [name, int(counts[munition_id])]))
	return Texts.t(empty_key) if parts.is_empty() else ", ".join(parts)


## Uçağın görevden sonraki durumu: hasarsız / tamirde N gün / kaybedildi.
func _fleet_chip(entry: Dictionary) -> PanelContainer:
	match str(entry.get("status", "ok")):
		"lost":
			return StatusChip.make(StatusChip.Kind.FAILED, Texts.t("debrief.status_lost"))
		"damaged":
			return StatusChip.make(StatusChip.Kind.MAINTENANCE, Texts.t("debrief.status_damaged", [int(entry.get("repair_days", 0))]))
	return StatusChip.make(StatusChip.Kind.READY, Texts.t("debrief.status_ok"))


## Ayrıntı satırı: solda soluk başlık, sağda değer (ve isteğe bağlı durum etiketi). Değer kutusunu döndürür.
func _detail(caption: String, value: String) -> HBoxContainer:
	var key := Label.new()
	key.theme_type_variation = "KitMuted"
	key.text = caption
	details.add_child(key)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	details.add_child(row)
	var label := Label.new()
	label.theme_type_variation = "KitBody"
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _centered(parent: Control, text: String, variation: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## Eylem çubuğu: birincil "Üsse Dön"; tekrar dene / hazırlık / ana menü ikincil. Kapalı düğmenin nedeni yazılır.
func _build_actions() -> void:
	shell.set_action_bar_visible(true)
	menu_button = ActionButton.make(Texts.t("result.to_menu"), ActionButton.Kind.SECONDARY, "menu")
	menu_button.activated.connect(func(): SceneFlow.go_to_menu(get_tree()))
	shell.action_left.add_child(menu_button)
	var mission_id := str(result.get("mission_id", ""))
	var outcome := fleet()
	var unavailable: bool = outcome.get("status", "ok") != "ok"
	# Uçak kaybedildi ya da tamire girdiyse aynı tipte hazır bir yedek varsa tekrar deneme onunla yapılır (KURALLAR §29).
	var spare: Dictionary = FleetRules.spare_aircraft(state, str(outcome.get("type_id", "")),
		str(result.get("aircraft_uid", ""))) if unavailable else {}
	retry_uid = str(result.get("aircraft_uid", "")) if spare.is_empty() else str(spare["uid"])
	var aircraft_uid := retry_uid
	var difficulty_id := str(result.get("difficulty_id", ""))
	retry_button = ActionButton.make(Texts.t("result.retry"), ActionButton.Kind.SECONDARY, "play")
	retry_button.activated.connect(func():
		SceneFlow.start_mission(get_tree(), catalog, loadout, weather_id, mission_id, aircraft_uid, difficulty_id))
	shell.action_center.add_child(retry_button)
	prep_button = ActionButton.make(Texts.t("result.to_prep"), ActionButton.Kind.SECONDARY, "mission")
	prep_button.activated.connect(func():
		SceneFlow.go_to_preparation(get_tree(), catalog, mission_id, aircraft_uid, difficulty_id))
	shell.action_center.add_child(prep_button)
	block_label = Label.new()
	block_label.theme_type_variation = "KitMuted"
	block_label.add_theme_color_override("font_color", UiTokens.WARNING)
	block_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	block_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block_label.custom_minimum_size = Vector2(UiTokens.px(260), 0)
	var note_gap := Control.new()   # uyarı yazısı düğmeye yapışmasın
	note_gap.custom_minimum_size = Vector2(UiTokens.px(UiTokens.SPACE_M), 0)
	shell.action_center.add_child(note_gap)
	shell.action_center.add_child(block_label)
	var graduated: bool = mission_id == "training_graduation" and is_success() and catalog.training_completed(state.best_scores) and not catalog.packages.missions.is_empty()
	var next_id: String = catalog.packages.first_mission_id()   # eğitimden sonra ilk paket görevi önerilir
	var next_map: String = catalog.get_map(str(catalog.get_mission(next_id).get("map_id", ""))).get("display_name", "") if graduated else ""
	to_base_button = ActionButton.make(Texts.t("explore.explore", [next_map]) if graduated else Texts.t("result.to_base"), ActionButton.Kind.PRIMARY, "overview")
	to_base_button.custom_minimum_size.x = UiTokens.px(260)
	if graduated:
		to_base_button.activated.connect(func(): SceneFlow.go_to_preparation(get_tree(), catalog, next_id, "", "", "missions"))
	else:
		to_base_button.activated.connect(func(): SceneFlow.go_to_base(get_tree(), catalog))
	shell.action_right.add_child(to_base_button)
	# Tamirdeki/kaybedilen uçakla tekrar uçulmaz; aynı yükleme depodaki mühimmata sığmalı (KURALLAR §72).
	var note := ""
	if unavailable and not spare.is_empty():
		note = Texts.t("result.retry_spare_" + str(outcome["status"]), [outcome["name"], spare["name"]])
		unavailable = false
	var short_of_stock: bool = outcome.has("munitions") and not LoadoutRules.fits_stock(loadout, outcome["munitions"])
	var reason := ""
	if unavailable:
		reason = Texts.t("result.retry_blocked_" + str(outcome["status"]), [outcome["name"]])
	elif short_of_stock:
		reason = Texts.t("result.retry_blocked_stock")
	retry_button.set_blocked(reason)
	prep_button.set_blocked(reason if unavailable else "")
	block_label.text = reason if reason != "" else note
	block_label.visible = block_label.text != ""


## Kredi dökümü: sıfır tutar işaretsiz yazılır ("−0" olmaz).
func _signed(sign: String, amount: int) -> String:
	return "0" if amount == 0 else sign + UiFormat.group_digits(amount)
