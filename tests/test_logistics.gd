extends SceneTree
## UI-09 testleri (UI/UX v2.0 §20–21): Tedarik ve Bakım ekranı. Kabul: dolu kapasite, yetersiz kredi, geçerli sipariş
## ve teslimatın tamamlanması eski davranışla eşleşir; hızlı çift tıklama çift sipariş vermez; bakım listesi kayıtla
## eşleşir, bakım yoksa anlamlı boş ekran, gün ilerleyince bakım güncellenir. Gerçek kayda ve ayarlara dokunmaz.
##   godot --headless --path . --script tests/test_logistics.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")

const SAVE := "user://test_logistics_save.json"
const OPTIONS := "user://test_logistics_options.json"

var _total := 0
var _failed := 0
var _catalog: RefCounted
var _rules: Dictionary


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	await process_frame
	root.size = Vector2i(1280, 720)
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(_catalog)
	Texts.load_locale(_catalog.language)
	_rules = _catalog.settings["fleet_settings"]
	await _market_cards()
	await _order_flow()
	await _double_click()
	await _blocked_orders()
	await _delivery_arrives()
	await _munitions()
	await _maintenance()
	await _maintenance_empty()
	await _layout()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## Başlangıç filosu (3 uçak), sabit kredi; isteğe bağlı bakım günleri (ac_1, ac_2, ...).
func _state(credits := 5000, repairs := []) -> RefCounted:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.credits = credits
	for i in repairs.size():
		var entry: Dictionary = state.aircraft[i]
		entry["repair_days"] = int(repairs[i])
		entry["hp"] = 40 + i * 10
	return state


func _open(tab_id := "market", type_id := "") -> Node:
	var old := current_scene
	SceneFlow.go_to_logistics(self, _catalog, tab_id, type_id)
	for i in 60:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			break
	await process_frame
	return current_scene


func _saved() -> RefCounted:
	return SaveService.load_or_create(_catalog)["state"]


func _market_cards() -> void:
	SaveService.save(_state())
	var screen: Node = await _open()
	_check("Tedarik ve Bakım açılır, tedarik sekmesi", screen.scene_file_path == SceneFlow.LOGISTICS_PATH
		and screen.pages["market"].visible and not screen.pages["maintenance"].visible, screen.scene_file_path)
	var ids: Array = _catalog.get_all_aircraft().map(func(a): return str(a["id"]))
	_check("katalogdaki her tip bir kart (katalog sırasıyla)", screen.cards.keys() == ids, screen.cards.keys())
	_check("başta başlangıç tipi seçili", screen.type_id == str(_rules["aircraft_id"]) and screen.cards[screen.type_id].selected, screen.type_id)
	var first: Dictionary = _catalog.get_aircraft(ids[0])
	_check("kartta fiyat ve teslim süresi", screen.cards[ids[0]]._subtitle.text == Texts.t("logistics.card_price",
		[_digits(int(first["price"])), int(_rules["replacement_days"])]), screen.cards[ids[0]]._subtitle.text)
	_check("kartta filodaki sayı", _has_text(screen.cards[ids[0]].footer, Texts.t("logistics.chip_owned", [3])), null)
	_check("üst şeritte hangar doluluğu", screen.shell.get_status("hangar") == "3/%d" % int(_rules["max_aircraft"]),
		screen.shell.get_status("hangar"))
	var target: String = ids[2]
	screen.cards[target].chosen.emit()
	var price := int(_catalog.get_aircraft(target)["price"])
	_check("kart seçimi ayrıntıyı değiştirir", screen.type_id == target and screen.name_label.text == str(_catalog.get_aircraft(target)["display_name"]), null)
	_check("sipariş özeti: fiyat, teslim, sonraki kredi, hangar", screen.get_order_value(Texts.t("logistics.price")) == Texts.t("logistics.credits_value", ["%s" % _digits(price)])
		and screen.get_order_value(Texts.t("logistics.delivery")) == Texts.t("logistics.days_value", [int(_rules["replacement_days"])])
		and screen.get_order_value(Texts.t("logistics.credits_after")) == Texts.t("logistics.credits_value", [_digits(5000 - price)])
		and screen.get_order_value(Texts.t("logistics.hangar_after")) == "4/%d" % int(_rules["max_aircraft"]),
		[screen.get_order_value(Texts.t("logistics.price")), screen.get_order_value(Texts.t("logistics.credits_after"))])
	_check("oyun değerleri katalogdan", screen.get_stat(Texts.t("hangar_v2.slots")) == Texts.t("hangar_v2.slots_value", [int(_catalog.get_aircraft(target)["game_stats"]["equipment_slots"])]), null)
	var first_id := str(_catalog.get_aircraft(target)["equipment_ids"][0]) if not (_catalog.get_aircraft(target)["equipment_ids"] as Array).is_empty() else ""
	_check("tedarikte uçağın taşıyabildiği mühimmatlar listelenir", (first_id == "" and screen.loadout_label.text == Texts.t("hangar_v2.loadout_none"))
		or (first_id != "" and screen.loadout_label.text.contains(str(_catalog.get_munition(first_id)["display_name"]))), screen.loadout_label.text)
	_check("seçim kaydı değiştirmez", _saved().credits == 5000 and _saved().deliveries.is_empty(), null)
	screen.set_tab("maintenance")
	_check("sekme değişir", screen.pages["maintenance"].visible and not screen.pages["market"].visible, null)


func _order_flow() -> void:
	SaveService.save(_state())
	var type_id: String = str(_catalog.get_all_aircraft()[1]["id"])
	var price := int(_catalog.get_aircraft(type_id)["price"])
	var screen: Node = await _open("market", type_id)
	_check("açılışta verilen tip seçili", screen.type_id == type_id, screen.type_id)
	_check("sipariş açık", not screen.order_button.disabled and not screen.reason_label.visible, screen.reason_label.text)
	screen.order_button.pressed.emit()
	var saved := _saved()
	_check("sipariş: kredi düşer, teslimat eklenir, kaydedilir", saved.credits == 5000 - price and saved.deliveries.size() == 1
		and saved.deliveries[0]["type_id"] == type_id and int(saved.deliveries[0]["days_left"]) == int(_rules["replacement_days"]),
		[saved.credits, saved.deliveries])
	_check("eski kuralla aynı: FleetRules.order_aircraft", _same_as_rules(type_id, saved), null)
	_check("ekran yenilenir: kredi, hangar, yolda etiketi", screen.shell.get_status("credits") == _digits(5000 - price)
		and screen.shell.get_status("hangar") == "4/%d" % int(_rules["max_aircraft"])
		and _has_text(screen.cards[type_id].footer, Texts.t("logistics.chip_coming", [1])), screen.shell.get_status("credits"))
	_check("yoldaki uçaklar listesinde", screen.delivery_list.get_child_count() == 1
		and _has_text(screen.delivery_list, Texts.t("cc.maint_days", [int(_rules["replacement_days"])])), null)
	_check("onay bildirimi", screen.toast.get_message() == Texts.t("base.order_done", [_catalog.get_aircraft(type_id)["display_name"],
		int(_rules["replacement_days"])]), screen.toast.get_message())
	_check("sekme başlığında yoldaki sayı", screen.tab_buttons["market"].text == Texts.t("logistics.tab_market", [1]), screen.tab_buttons["market"].text)


## Aynı başlangıç durumunda doğrudan kural komutu aynı sonucu verir (ekran kendi değerini üretmez).
func _same_as_rules(type_id: String, saved: RefCounted) -> bool:
	var reference := _state()
	FleetRules.order_aircraft(reference, _catalog, type_id)
	return reference.credits == saved.credits and reference.deliveries == saved.deliveries.map(func(d): return {"days_left": int(d["days_left"]), "type_id": d["type_id"]})


func _double_click() -> void:
	SaveService.save(_state())
	var screen: Node = await _open()
	screen.order_button.pressed.emit()
	screen.order_button.pressed.emit()
	_check("hızlı çift tıklama tek sipariş", _saved().deliveries.size() == 1, _saved().deliveries.size())


func _blocked_orders() -> void:
	var type_id: String = str(_rules["aircraft_id"])
	var price := int(_catalog.get_aircraft(type_id)["price"])
	SaveService.save(_state(price - 1))
	var screen: Node = await _open()
	var reason := Texts.t("logistics.blocked_credits", ["1"])
	_check("kredi yetmezse sipariş kapalı, neden yazılı", screen.order_button.disabled and screen.order_button.get_block_reason() == reason
		and screen.reason_label.visible and screen.reason_label.text == reason, screen.reason_label.text)
	_check("kredi yetmezse sonraki kredi —", screen.get_order_value(Texts.t("logistics.credits_after")) == "—", null)
	screen._on_order()
	_check("kapalıyken komut sipariş vermez", _saved().deliveries.is_empty() and _saved().credits == price - 1, null)
	var full := _state(100000)
	while full.aircraft.size() + full.deliveries.size() < int(_rules["max_aircraft"]):
		full.deliveries.append({"days_left": 3, "type_id": type_id})
	SaveService.save(full)
	screen = await _open()
	_check("hangar doluysa (yoldakilerle) sipariş kapalı", screen.order_button.disabled
		and screen.reason_label.text == Texts.t("base.order_full", [int(_rules["max_aircraft"])]), screen.reason_label.text)
	_check("dolu hangar uyarı renginde", screen.shell._status_values["hangar"].get_theme_color("font_color") == UiTokens.WARNING, null)


## Teslimat: Sonraki Gün ile günler azalır, süre dolunca uçak filoya katılır (FleetRules.advance_day).
func _delivery_arrives() -> void:
	SaveService.save(_state())
	var screen: Node = await _open()
	var type_id: String = screen.type_id
	screen.order_button.pressed.emit()
	for day in int(_rules["replacement_days"]):
		screen.next_day_button._locked_until = 0   # kilit süresini beklemeden ardışık günler
		screen.next_day_button.pressed.emit()
	var saved := _saved()
	_check("teslim süresi dolunca uçak filoda", saved.deliveries.is_empty() and saved.aircraft.size() == 4
		and saved.aircraft[-1]["type_id"] == type_id, [saved.deliveries, saved.aircraft.size()])
	_check("ekranda filodaki sayı artar, yolda biter", _has_text(screen.cards[type_id].footer, Texts.t("logistics.chip_owned", [4]))
		and not _has_text(screen.cards[type_id].footer, Texts.t("logistics.chip_coming", [1]))
		and _has_text(screen.delivery_list, Texts.t("logistics.no_deliveries")), null)
	_check("gün raporu bildirimde", screen.toast.get_message() == screen.last_report and screen.last_report != "", screen.last_report)
	_check("üs günü ilerledi", screen.shell.get_status("day") == str(saved.day) and saved.day == 1 + int(_rules["replacement_days"]), saved.day)


## Mühimmat sekmesi (KURALLAR §72): kartlar, sipariş özeti, paket siparişi, üst sınır, teslimat ve kredi engeli.
func _munitions() -> void:
	var state := _state(5000)
	state.munitions["tolun"] = 11
	SaveService.save(state)
	var screen: Node = await _open("munitions")
	var ids: Array = _catalog.get_all_munitions().map(func(m): return str(m["id"]))
	_check("mühimmat sekmesi: katalogdaki her mühimmat bir kart, ilki seçili", screen.pages["munitions"].visible
		and screen.munition_cards.keys() == ids and screen.munition_id == ids[0], screen.munition_cards.keys())
	_check("kartta paket, fiyat, teslim ve depo", screen.munition_cards["standard"]._subtitle.text == Texts.t("logistics.munition_pack", [2, "40", 1])
		and _has_text(screen.munition_cards["standard"].footer, Texts.t("logistics.chip_depot", [8, 24])), screen.munition_cards["standard"]._subtitle.text)
	screen.select_munition("standard")
	_check("sipariş özeti: fiyat, paket, teslim, sonraki kredi ve depo", screen.get_munition_order_value(Texts.t("logistics.price")) == Texts.t("logistics.credits_value", ["40"])
		and screen.get_munition_order_value(Texts.t("logistics.pack_size")) == Texts.t("logistics.pack_size_value", [2])
		and screen.get_munition_order_value(Texts.t("logistics.delivery")) == Texts.t("logistics.days_value", [1])
		and screen.get_munition_order_value(Texts.t("logistics.credits_after")) == Texts.t("logistics.credits_value", [_digits(4960)])
		and screen.get_munition_order_value(Texts.t("logistics.depot_after")) == Texts.t("logistics.depot_value", [10, 24]),
		[screen.get_munition_order_value(Texts.t("logistics.credits_after")), screen.get_munition_order_value(Texts.t("logistics.depot_after"))])
	_check("seçim kaydı değiştirmez", _saved().credits == 5000 and _saved().munition_deliveries.is_empty(), null)
	screen._on_order_munitions()
	var saved := _saved()
	_check("paket siparişi: kredi düşer, paket yola çıkar, kaydedilir", saved.credits == 4960
		and saved.munition_deliveries == [{"days_left": 1, "munition_id": "standard", "count": 2}], [saved.credits, saved.munition_deliveries])
	_check("ekran yenilenir: yolda etiketi, sekme başlığı, liste, bildirim", _has_text(screen.munition_cards["standard"].footer, Texts.t("logistics.chip_coming", [2]))
		and screen.tab_buttons["munitions"].text == Texts.t("logistics.tab_munitions", [1]) and screen.munition_delivery_list.get_child_count() == 1
		and screen.toast.get_message() == Texts.t("logistics.pack_ordered", ["MAM-L", 2, 1]), screen.toast.get_message())
	screen.select_munition("tolun")
	# BİLGİ-1c: menzil birimli, güdüm açıklamalı, taşıyan uçaklar listeli.
	_check("mühimmat özellikleri birimli ve açıklamalı", screen._grid_value(screen.munition_stats_grid, Texts.t("logistics.m_range")) == Texts.t("hangar_v2.camera_value", [_digits(1300)])
		and screen._grid_value(screen.munition_stats_grid, Texts.t("logistics.m_guidance")) == Texts.t("logistics.m_guidance_gps")
		and screen._grid_value(screen.munition_stats_grid, Texts.t("logistics.m_slots")) == Texts.t("hangar_v2.slots_value", [4]),
		screen._grid_value(screen.munition_stats_grid, Texts.t("logistics.m_range")))
	_check("mühimmatı taşıyan uçaklar listelenir", screen.carriers_label.text.contains(str(_catalog.get_aircraft("uav_anka3")["display_name"]))
		and not screen.carriers_label.text.contains(str(_catalog.get_aircraft("uav_01")["display_name"])), screen.carriers_label.text)
	_check("Tolun 11 + 1 paket sığar: sipariş açık", not screen.munition_order_button.disabled, screen.munition_order_button.get_block_reason())
	screen._on_order_munitions()
	_check("üst sınırda sipariş kapalı, neden yazılı", screen.munition_order_button.disabled
		and screen.munition_order_button.get_block_reason() == Texts.t("logistics.blocked_depot", [12])
		and screen.get_munition_order_value(Texts.t("logistics.depot_after")) == Texts.t("logistics.depot_value", [12, 12]), screen.munition_order_button.get_block_reason())
	screen._on_next_day()
	saved = _saved()
	_check("gün sonrası: MAM-L paketi depoda, gün raporunda yazar", saved.munitions["standard"] == 10 and saved.munition_deliveries.size() == 1
		and screen.last_report.contains(Texts.t("base.day_packs", [1]))
		and _has_text(screen.munition_cards["standard"].footer, Texts.t("logistics.chip_depot", [10, 24])), [saved.munitions, screen.last_report])
	SaveService.save(_state(10))
	screen = await _open("munitions")
	_check("kredi yetmezse paket siparişi kapalı", screen.munition_order_button.disabled
		and screen.munition_order_button.get_block_reason() == Texts.t("logistics.blocked_credits", ["10"])
		and screen.get_munition_order_value(Texts.t("logistics.credits_after")) == "—", screen.munition_order_button.get_block_reason())


func _maintenance() -> void:
	SaveService.save(_state(5000, [3, 1]))
	var screen: Node = await _open("maintenance")
	_check("bakım sekmesi açılır", screen.pages["maintenance"].visible and screen.tab_buttons["maintenance"].button_pressed, null)
	var rows: Array = screen.maintenance_list.get_children()
	_check("iki bakım kaydı, en yakın önce", rows.size() == 2 and rows[0].get_meta("uid") == "ac_2" and rows[1].get_meta("uid") == "ac_1",
		rows.map(func(r): return r.get_meta("uid", "")))
	_check("kalan gün etiketi", _has_text(rows[0], Texts.t("logistics.repair_days", [1])) and _has_text(rows[1], Texts.t("logistics.repair_days", [3])), null)
	var max_hp := int(_catalog.get_aircraft("uav_01")["game_stats"]["hp"])
	var hull: Node = rows[0].get_child(2)
	_check("gövde kayıttan", hull.current == 50.0 and hull.maximum == float(max_hp), [hull.current, hull.maximum])
	_check("göstergeler: 2 bakımda, ilk hazır 1 gün, günlük onarım", screen.maintenance_kpis["count"].get_value() == "2"
		and screen.maintenance_kpis["soonest"].get_value() == Texts.t("logistics.days_value", [1])
		and screen.maintenance_kpis["rate"].get_value() == str(int(_rules["repair_hp_per_day"])), null)
	_check("tamir düğmesi yok (yalnız bilgi)", not _has_text(screen.pages["maintenance"], Texts.t("result.retry")), null)
	screen.next_day_button.pressed.emit()
	rows = screen.maintenance_list.get_children()
	var saved := _saved()
	_check("gün sonrası: biten bakım listeden çıkar", rows.size() == 1 and rows[0].get_meta("uid") == "ac_1"
		and _has_text(rows[0], Texts.t("logistics.repair_days", [2])), rows.size())
	_check("biten uçak tam gövdeyle hazır (kayıt)", int(saved.get_aircraft("ac_2")["repair_days"]) == 0
		and int(saved.get_aircraft("ac_2")["hp"]) == max_hp, saved.get_aircraft("ac_2"))
	_check("sekme başlığı güncellenir", screen.tab_buttons["maintenance"].text == Texts.t("logistics.tab_maintenance", [1]), null)
	rows[0].get_child(4).pressed.emit()
	for i in 4:
		await process_frame
	_check("Hangarda gör: hangar o uçakla, bakım filtresiyle", current_scene.scene_file_path == SceneFlow.HANGAR_PATH
		and current_scene.aircraft_uid == "ac_1" and current_scene.filter_id == "maintenance", current_scene.scene_file_path)


func _maintenance_empty() -> void:
	SaveService.save(_state())
	var screen: Node = await _open("maintenance")
	var empty: Node = screen.maintenance_list.get_child(0)
	_check("bakım yoksa olumlu boş durum", screen.maintenance_list.get_child_count() == 1 and empty.has_method("get_title")
		and empty.get_title() == Texts.t("cc.maint_empty_title"), null)
	_check("bakım yoksa ilk hazır —", screen.maintenance_kpis["soonest"].get_value() == "—", null)
	screen._unhandled_input(_escape())
	for i in 4:
		await process_frame
	_check("Esc → Komuta Merkezi", current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, current_scene.scene_file_path)


## 1280x720 ve 21:9: birincil eylem ve bakım satırları ekranda, paneller çakışmaz.
func _layout() -> void:
	SaveService.save(_state(5000, [2, 1]))
	var host := Control.new()
	root.add_child(host)
	var screen: Control = load(SceneFlow.LOGISTICS_PATH).instantiate()
	screen.catalog = _catalog
	host.add_child(screen)
	for width in [1280.0, 2240.0]:
		host.size = Vector2(width, 720)
		screen.set_tab("market")
		for i in 3:
			await process_frame
		var label := "%dx720" % int(width)
		var area := Rect2(Vector2.ZERO, host.size)
		var button: Rect2 = screen.order_button.get_global_rect()
		_check(label + ": Sipariş Ver ekranda", area.encloses(button) and button.size.y >= 30.0, button)
		var cards: Rect2 = screen.card_grid.get_parent().get_global_rect()
		var details: Rect2 = screen.name_label.get_parent().get_parent().get_global_rect()
		_check(label + ": kartlar ve ayrıntı çakışmaz", not cards.intersects(details) and area.encloses(details), [cards, details])
		_check(label + ": yoldaki uçaklar paneli görünür", screen.delivery_list.get_parent().get_global_rect().size.y >= 40.0,
			screen.delivery_list.get_parent().get_global_rect())
		screen.set_tab("maintenance")
		for i in 3:
			await process_frame
		var rows: Array = screen.maintenance_list.get_children()
		var link: Rect2 = rows[0].get_child(4).get_global_rect()
		_check(label + ": bakım satırı bağlantısı ekranda", area.encloses(link), link)
	host.queue_free()
	await process_frame


func _digits(value: int) -> String:
	return UiFormat.group_digits(value)


func _has_text(node: Node, text: String) -> bool:
	if node is Label and node.text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _escape() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	return event


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
