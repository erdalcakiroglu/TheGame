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
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale(str(_catalog.settings["locale"]))
	await _routing()
	OptionsService.save_ui_style("modern")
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
	state.add_aircraft(_catalog, "uav_scout")
	var repairing: Dictionary = state.get_aircraft("ac_2")
	repairing["hp"] = 50
	repairing["repair_days"] = 2
	state.deliveries.append({"days_left": 3, "type_id": "uav_heavy"})
	state.deliveries.append({"days_left": 1, "type_id": "uav_heavy"})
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
	_check("klasikte üs eski ekrandır", SceneFlow.base_path() == SceneFlow.BASE_PATH, SceneFlow.base_path())
	SaveService.save(_sample_state())
	var old: Node = await _open_base()
	_check("klasikte eski üs ekranı ve Ana Menü düğmesi", old.scene_file_path == SceneFlow.BASE_PATH
		and old._back_button.text == Texts.t("result.to_menu"), old.scene_file_path)
	OptionsService.save_ui_style("modern")
	_check("yeni arayüzde üs Komuta Merkezi'dir", SceneFlow.base_path() == SceneFlow.COMMAND_CENTER_PATH, SceneFlow.base_path())
	OptionsService.save_ui_style("classic")


## UX-04: üst şerit, göstergeler ve paneller kayıtla ve eski üs ekranıyla aynı sayıları gösterir.
func _numbers() -> void:
	var state := _sample_state()
	SaveService.save(state)
	var before := FileAccess.get_file_as_string(SAVE)
	var cc: Node = await _open_base()
	_check("yeni arayüzde Komuta Merkezi açılır", cc.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, cc.scene_file_path)
	_check("üst şerit: gün, kredi, filo", cc.shell.get_status("day") == "12" and cc.shell.get_status("credits") == "4.321"
		and cc.shell.get_status("fleet") == "4/12", [cc.shell.get_status("day"), cc.shell.get_status("credits"), cc.shell.get_status("fleet")])
	_check("göstergeler: hazır 3, bakımda 1, tedarikte 2, hangar 6/12", cc.kpis["ready"].get_value() == "3"
		and cc.kpis["maintenance"].get_value() == "1" and cc.kpis["supply"].get_value() == "2" and cc.kpis["hangar"].get_value() == "6/12",
		[cc.kpis["ready"].get_value(), cc.kpis["maintenance"].get_value(), cc.kpis["supply"].get_value(), cc.kpis["hangar"].get_value()])
	_check("en kısa bakım ve ilk teslim günü", cc.kpis["maintenance"].get_sub() == Texts.t("cc.kpi_maintenance_sub", [2])
		and cc.kpis["supply"].get_sub() == Texts.t("cc.kpi_supply_sub", [1]), [cc.kpis["maintenance"].get_sub(), cc.kpis["supply"].get_sub()])
	_check("hangar çubuğu yarı dolu", is_equal_approx(cc.kpis["hangar"].get_bar().get_ratio(), 0.5), cc.kpis["hangar"].get_bar().get_ratio())
	var types: Array = cc.fleet_list.get_children().map(func(r): return r.get_meta("type_id", ""))
	_check("filo özeti katalog sırasıyla tip başına", types == ["uav_01", "uav_scout", "uav_heavy"], types)
	var first: HBoxContainer = cc.fleet_list.get_child(0)
	var chips: Array = first.get_children().filter(func(c): return c.has_method("get_text")).map(func(c): return c.get_text())
	_check("TB2 satırı: 2 hazır, 1 bakımda", chips == [Texts.t("cc.fleet_ready", [2]), Texts.t("cc.fleet_repair", [1])], chips)
	_check("bakım ve tedarik: 1 bakım + 2 teslimat, en yakın önce", cc.maintenance_list.get_child_count() == 3
		and _chip_text(cc.maintenance_list.get_child(1)) == Texts.t("cc.maint_days", [1]), cc.maintenance_list.get_child_count())
	var newest: Dictionary = state.history[-1]
	_check("son 5 görev, en yeni önce", cc.history_list.get_child_count() == 5
		and _row_title(cc.history_list.get_child(0)) == str(_catalog.get_mission(newest["mission_id"])["display_name"]),
		cc.history_list.get_child_count())
	_check("ekranı açmak kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)
	# Eski üs ekranıyla eşleşme (aynı kayıt)
	var old: Control = load(SceneFlow.BASE_PATH).instantiate()
	root.add_child(old)
	await process_frame
	_check("eski ekranla aynı: kullanımda/bakımda/tedarikte", old._sections["in_use"]["heading"].text == Texts.t("base.section_in_use", [3])
		and old._sections["maintenance"]["heading"].text == Texts.t("base.section_maintenance", [1])
		and old._sections["supply"]["heading"].text == Texts.t("base.section_supply", [2]), old._sections["in_use"]["heading"].text)
	_check("eski ekranla aynı: kapasite", old._capacity_label.text == Texts.t("base.capacity", [4, 12, 2]), old._capacity_label.text)
	old.queue_free()


func _chip_text(row: Node) -> String:
	for child in row.get_children():
		if child.has_method("get_text") and child is PanelContainer:
			return child.get_text()
	return ""


func _row_title(row: Node) -> String:
	return (row.get_child(1).get_child(0) as Label).text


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
		and cc.shell.get_status("fleet") == "%d/12" % owned and cc.kpis["supply"].get_value() == str(saved.deliveries.size())
		and cc.kpis["hangar"].get_value() == "%d/12" % (owned + saved.deliveries.size()),
		[cc.shell.get_status("fleet"), cc.kpis["supply"].get_value()])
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
	_check("Görev Merkezi düğmesinde klasik ekran ipucu yok", cc.shell.get_nav_button("missions").tooltip_text
		!= Texts.t("cc.classic_hint", [Texts.t("cc.nav_missions")]), cc.shell.get_nav_button("missions").tooltip_text)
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
	SceneFlow.go_to_classic_base(self, _catalog)   # klasik üs ekranı yeni arayüzde de geri Komuta Merkezi'ne döner
	for i in 3:
		await process_frame
	var old: Node = current_scene
	_check("klasik üs ekranı açılabilir", old.scene_file_path == SceneFlow.BASE_PATH, old.scene_file_path)
	_check("klasik ekranda geri Komuta Merkezi'ne döner", old._back_button.text == Texts.t("cc.back_to_cc"), old._back_button.text)
	old._back_button.pressed.emit()
	for i in 3:
		await process_frame
	cc = current_scene
	_check("Komuta Merkezi'ne dönülür", cc.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, cc.scene_file_path)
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
	_check("Esc ana menüye döner (yeni menü)", current_scene.scene_file_path == SceneFlow.MENU_V2_PATH, current_scene.scene_file_path)
	cc = await _open_base()
	cc.shell.back_requested.emit()
	for i in 3:
		await process_frame
	_check("geri düğmesi ana menüye döner", current_scene.scene_file_path == SceneFlow.MENU_V2_PATH, current_scene.scene_file_path)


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
