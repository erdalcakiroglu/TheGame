extends SceneTree
## UI-03 Komuta Merkezi testleri (UI/UX v2.0 §18, UX-04/08/15/16). Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_command_center.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const DayReport := preload("res://scripts/ui/day_report.gd")

const SAVE := "user://test_cc_save.json"
const OPTIONS := "user://test_cc_options.json"

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(_catalog)
	Texts.load_locale(_catalog.language)
	await _routing()
	await _numbers()
	await _next_day()
	await _empty_save()
	await _navigation()
	await _layout()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## Örnek filo: 3 TB2 (biri bakımda), 1 ANKA; yolda 2 AKINCI; 7 görev kaydı.
func _sample_state() -> RefCounted:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.day = 12
	state.credits = 4321
	state.add_aircraft(_catalog, "uav_anka")
	var repairing: Dictionary = state.get_aircraft("ac_2")
	repairing["hp"] = 50
	repairing["repair_days"] = 2
	state.deliveries.append({"days_left": 3, "type_id": "uav_akinci"})
	state.deliveries.append({"days_left": 1, "type_id": "uav_akinci"})
	state.munitions["standard"] = 3
	state.munitions["tolun"] = 0
	state.munition_deliveries.append({"days_left": 1, "munition_id": "standard", "count": 2})
	var missions: Array = _catalog.get_all_missions()
	for i in 7:
		state.history.append({"day": i + 1, "mission_id": missions[i % missions.size()]["id"], "success": i % 2 == 0,
			"score": 100 + i, "aircraft_uid": "ac_1", "aircraft_name": "İHA-01"})
	return state


func _open_base() -> Node:
	SceneFlow.go_to_base(self, _catalog)
	for i in 3:
		await process_frame
	return current_scene


func _routing() -> void:
	SaveService.save(_sample_state())
	var cc: Node = await _open_base()
	_check("üs Komuta Merkezi'dir", cc.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, cc.scene_file_path)


## UX-04: üst şerit, göstergeler ve paneller kayıtla aynı sayıları gösterir.
func _numbers() -> void:
	var state := _sample_state()
	SaveService.save(state)
	var before := FileAccess.get_file_as_string(SAVE)
	var cc: Node = await _open_base()
	_check("Komuta Merkezi açılır", cc.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, cc.scene_file_path)
	_check("üst şerit: gün ve kredi; filo yalnız göstergede (§144)", cc.shell.get_status("day") == "12"
		and cc.shell.get_status("credits") == "4.321" and cc.shell.get_status("fleet") == "",
		[cc.shell.get_status("day"), cc.shell.get_status("credits"), cc.shell.get_status("fleet")])
	_check("sıradaki görev kartı: açık ve puansız ilk görev", cc.next_card.visible and cc.next_mission_id != ""
		and cc.next_title.text == str(cc.catalog.get_mission(cc.next_mission_id)["display_name"])
		and cc.catalog.mission_requirement(cc.next_mission_id, cc.state.best_scores, cc.state) == ""
		and not cc.state.best_scores.has(cc.next_mission_id), cc.next_mission_id)
	_check("göstergeler: hazır 3, bakımda 1, tedarikte 2, hangar 6/12", cc.kpis["ready"].get_value() == "3"
		and cc.kpis["maintenance"].get_value() == "1" and cc.kpis["supply"].get_value() == "2" and cc.kpis["hangar"].get_value() == "6/12",
		[cc.kpis["ready"].get_value(), cc.kpis["maintenance"].get_value(), cc.kpis["supply"].get_value(), cc.kpis["hangar"].get_value()])
	_check("en kısa bakım ve ilk teslim günü", cc.kpis["maintenance"].get_sub() == Texts.t("cc.kpi_maintenance_sub", [2])
		and cc.kpis["supply"].get_sub() == Texts.t("cc.kpi_supply_sub", [1]), [cc.kpis["maintenance"].get_sub(), cc.kpis["supply"].get_sub()])
	_check("hangar çubuğu yarı dolu", is_equal_approx(cc.kpis["hangar"].get_bar().get_ratio(), 0.5), cc.kpis["hangar"].get_bar().get_ratio())
	var types: Array = cc.fleet_list.get_children().map(func(r): return r.get_meta("type_id", ""))
	_check("filo özeti katalog sırasıyla tip başına", types == ["uav_tb2", "uav_anka", "uav_akinci"], types)
	var first: HBoxContainer = cc.fleet_list.get_child(0)
	var chips: Array = first.get_children().filter(func(c): return c.has_method("get_text")).map(func(c): return c.get_text())
	_check("TB2 satırı: 2 hazır, 1 bakımda", chips == [Texts.t("cc.fleet_ready", [2]), Texts.t("cc.fleet_repair", [1])], chips)
	var depot_ids: Array = cc.depot_list.get_children().map(func(r): return r.get_meta("munition_id", ""))
	_check("mühimmat deposu: filonun taşıdıkları, katalog sırasıyla (§72)", depot_ids == ["light", "standard", "heavy", "teber", "tolun", "cirit", "lumtas", "somj"], depot_ids)
	var standard_row: HBoxContainer = cc.depot_list.get_child(1)
	_check("MAM-L satırı: 3 / 24 ve 2 yolda", _row_subtitle(standard_row) == Texts.t("cc.depot_count", [3, 24])
		and _chip_text(standard_row) == Texts.t("cc.fleet_supply", [2]), [_row_subtitle(standard_row), _chip_text(standard_row)])
	_check("Tolun satırı: depoda yok uyarısı", _chip_text(cc.depot_list.get_child(4)) == Texts.t("cc.depot_empty"), _chip_text(cc.depot_list.get_child(4)))
	_check("bakım ve tedarik: 1 bakım + 2 teslimat, en yakın önce", cc.maintenance_list.get_child_count() == 3
		and _chip_text(cc.maintenance_list.get_child(1)) == Texts.t("cc.maint_days", [1]), cc.maintenance_list.get_child_count())
	var newest: Dictionary = state.history[-1]
	_check("son 5 görev, en yeni önce", cc.history_list.get_child_count() == 5
		and _row_title(cc.history_list.get_child(0)) == str(_catalog.get_mission(newest["mission_id"])["display_name"]),
		cc.history_list.get_child_count())
	_check("ekranı açmak kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)


func _chip_text(row: Node) -> String:
	for child in row.get_children():
		if child.has_method("get_text") and child is PanelContainer:
			return child.get_text()
	return ""


func _row_title(row: Node) -> String:
	return (row.get_child(1).get_child(0) as Label).text


func _row_subtitle(row: Node) -> String:
	return (row.get_child(1).get_child(1) as Label).text


## UX-04/08: gün bir kez ilerler; kayıt, üst şerit ve paneller aynı yeni durumu gösterir.
func _next_day() -> void:
	SaveService.save(_sample_state())
	var cc: Node = await _open_base()
	var expected: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var expected_report := DayReport.advance(expected, _catalog)   # aynı kurallarla beklenen sonuç
	SaveService.save(_sample_state())   # kaydı geri yükle (ekran kendi durumunu kullanır)
	cc.next_day_button.pressed.emit()
	cc.next_day_button.pressed.emit()   # hızlı ikinci basış
	await process_frame
	var saved: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("çift basışta gün bir kez ilerler ve kaydedilir", saved.day == 13 and cc.state.day == 13, [saved.day, cc.state.day])
	_check("gün raporu eski kurallarla aynı ve bildirimde", cc.last_report == expected_report and cc.toast.get_message() == expected_report,
		[cc.last_report, expected_report])
	var owned: int = saved.aircraft.size()
	_check("yeni gün sonrası üst şerit ve göstergeler tutarlı", cc.shell.get_status("day") == "13"
		and cc.kpis["supply"].get_value() == str(saved.deliveries.size())
		and cc.kpis["hangar"].get_value() == "%d/12" % (owned + saved.deliveries.size()),
		[cc.kpis["hangar"].get_value(), cc.kpis["supply"].get_value()])
	_check("bakım günü azalır", cc.kpis["maintenance"].get_sub() == Texts.t("cc.kpi_maintenance_sub", [1]), cc.kpis["maintenance"].get_sub())
	await create_timer(0.5).timeout
	cc.next_day_button.pressed.emit()
	await process_frame
	_check("kilit bitince yeniden ilerler", SaveService.load_or_create(_catalog)["state"].day == 14, null)


## Boş durumlar: bakım yoksa olumlu, görev yoksa yönlendirmeli.
func _empty_save() -> void:
	DirAccess.remove_absolute(SAVE)
	var cc: Node = await _open_base()
	var maintenance: Node = cc.maintenance_list.get_child(0)
	var history: Node = cc.history_list.get_child(0)
	_check("bakım yoksa olumlu boş durum", cc.maintenance_list.get_child_count() == 1 and maintenance.has_method("get_title")
		and maintenance.get_title() == Texts.t("cc.maint_empty_title"), null)
	_check("görev yoksa boş durum ve eylem", history.has_method("get_action_button") and history.get_action_button().visible, null)
	_check("geçmiş boşken İstatistik menüde gizli (§24.3)", not cc.shell.get_nav_button("stats").visible, null)
	history.get_action_button().pressed.emit()
	for i in 3:
		await process_frame
	_check("boş durum eylemi Görev Merkezi'ni açar", current_scene.scene_file_path == SceneFlow.MISSION_CENTER_PATH,
		current_scene.scene_file_path)


## UX-15: menü, ayarlar, Esc ve geri.
func _navigation() -> void:
	SaveService.save(_sample_state())
	var cc: Node = await _open_base()
	_check("geçmiş varken İstatistik menüde etkin", cc.shell.get_nav_button("stats").visible
		and not cc.shell.get_nav_button("stats").disabled, null)
	cc.shell.get_nav_button("stats").pressed.emit()
	for i in 3:
		await process_frame
	_check("İstatistik Kayıtlar ekranını istatistik sekmesinde açar", current_scene.scene_file_path == SceneFlow.RECORDS_PATH
		and current_scene.tab_id == "stats", current_scene.scene_file_path)
	cc = await _open_base()
	cc.shell.get_nav_button("history").pressed.emit()
	for i in 3:
		await process_frame
	_check("Geçmiş Kayıtlar ekranını geçmiş sekmesinde açar", current_scene.scene_file_path == SceneFlow.RECORDS_PATH
		and current_scene.tab_id == "history", current_scene.scene_file_path)
	cc = await _open_base()
	cc.shell.get_nav_button("settings").pressed.emit()
	await process_frame
	_check("Ayarlar katmanı açılır", cc.settings_panel.visible, null)
	cc.settings_panel._unhandled_input(_escape())
	await process_frame
	_check("Esc ayarları kapatır, Komuta Merkezi'nde kalınır", not cc.settings_panel.visible and current_scene == cc
		and cc.shell.get_nav_button("overview").button_pressed, null)
	cc.shell.get_nav_button("hangar").pressed.emit()
	for i in 3:
		await process_frame
	_check("Hangar yeni hangar ekranını açar", current_scene.scene_file_path == SceneFlow.HANGAR_PATH
		and current_scene.filter_id == "all", current_scene.scene_file_path)
	cc = await _open_base()
	cc.shell.get_nav_button("missions").pressed.emit()
	for i in 3:
		await process_frame
	_check("Görev Merkezi yeni ekranı açar", current_scene.scene_file_path == SceneFlow.MISSION_CENTER_PATH,
		current_scene.scene_file_path)
	cc = await _open_base()
	cc.shell.get_nav_button("market").pressed.emit()
	for i in 3:
		await process_frame
	_check("Tedarik yeni Tedarik ve Bakım ekranını açar", current_scene.scene_file_path == SceneFlow.LOGISTICS_PATH
		and current_scene.tab_id == "market", current_scene.scene_file_path)
	cc = await _open_base()
	cc.kpis["supply"]._gui_input(_click())
	for i in 3:
		await process_frame
	_check("Tedarikte göstergesi tedarik sekmesini açar", current_scene.scene_file_path == SceneFlow.LOGISTICS_PATH
		and current_scene.tab_id == "market", current_scene.scene_file_path)
	cc = await _open_base()
	cc.kpis["maintenance"]._gui_input(_click())
	for i in 3:
		await process_frame
	_check("Bakım göstergesi bakım sekmesini açar", current_scene.scene_file_path == SceneFlow.LOGISTICS_PATH
		and current_scene.tab_id == "maintenance", current_scene.scene_file_path)
	cc = await _open_base()
	cc.shell.get_nav_button("maintenance").pressed.emit()
	for i in 3:
		await process_frame
	_check("Bakım menüsü bakım sekmesini açar", current_scene.scene_file_path == SceneFlow.LOGISTICS_PATH
		and current_scene.tab_id == "maintenance", current_scene.scene_file_path)
	cc = await _open_base()
	cc.kpis["ready"]._gui_input(_click())
	for i in 3:
		await process_frame
	_check("Göreve hazır göstergesi hangarı hazır filtresiyle açar", current_scene.scene_file_path == SceneFlow.HANGAR_PATH
		and current_scene.filter_id == "ready", null)
	cc = await _open_base()
	cc._unhandled_input(_escape())
	for i in 3:
		await process_frame
	_check("Esc ana menüye döner ", current_scene.scene_file_path == SceneFlow.MENU_PATH, current_scene.scene_file_path)
	cc = await _open_base()
	cc.shell.back_requested.emit()
	for i in 3:
		await process_frame
	_check("geri düğmesi ana menüye döner", current_scene.scene_file_path == SceneFlow.MENU_PATH, current_scene.scene_file_path)


func _escape() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	return event


func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


## UX-16: 1280×720 ve 21:9'da göstergeler ve paneller ekranda, birbirine binmez.
func _layout() -> void:
	SaveService.save(_sample_state())
	var host := Control.new()
	root.add_child(host)
	var cc: Control = load(SceneFlow.COMMAND_CENTER_PATH).instantiate()
	host.add_child(cc)
	for width in [1280.0, 2240.0]:
		host.size = Vector2(width, 720)
		for i in 3:
			await process_frame
		var label := "%dx720" % int(width)
		var screen := Rect2(Vector2.ZERO, host.size)
		var cards: Array = cc.kpis.values().map(func(c): return c.get_global_rect())
		_check(label + ": göstergeler ekranda", cards.all(func(r): return screen.encloses(r)), cards)
		var overlap := false
		for i in cards.size():
			for j in range(i + 1, cards.size()):
				overlap = overlap or cards[i].intersects(cards[j])
		_check(label + ": göstergeler çakışmaz", not overlap, cards)
		var fleet_panel: Rect2 = cc.fleet_list.get_parent().get_parent().get_global_rect()
		_check(label + ": paneller göstergelerin altında", fleet_panel.position.y >= cards[0].end.y, [fleet_panel, cards[0]])
		_check(label + ": üst şerit içeriği sığar", cc.shell.top_bar.get_combined_minimum_size().x <= width,
			cc.shell.top_bar.get_combined_minimum_size())
	host.queue_free()
	await process_frame


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
