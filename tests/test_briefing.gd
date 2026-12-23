extends SceneTree
## UI-06 Görev Hazırlığı testleri (UI/UX v2.0 §23): eski hazırlık ekranının işlevleri (görev, uçak, hava,
## gün saati, zorluk, ekipman adetleri, Doldur, kapasite, bedel, geri/başlat) ve aynı doğrulama sonuçları.
## Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_briefing.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const LoadoutRulesCount := preload("res://scripts/systems/loadout_rules.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")

const SAVE := "user://test_briefing_save.json"
const OPTIONS := "user://test_briefing_options.json"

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
	await _initial()
	await _equipment()
	await _stock()
	await _aircraft_change()
	await _environment()
	await _bonus()
	await _no_aircraft()
	await _back()
	await _layout()
	await _start()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## Filo: ac_1..3 TB2 (ac_2 bakımda), ac_4 Akıncı, ac_5 ANKA-3; kredi 1000.
func _state() -> RefCounted:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.add_aircraft(_catalog, "uav_akinci")
	state.add_aircraft(_catalog, "uav_anka3")
	state.get_aircraft("ac_2")["repair_days"] = 2
	state.get_aircraft("ac_2")["hp"] = 40
	state.credits = 1000
	for munition_id in state.munitions:   # depo sınırı yalnız _stock() testinde sınanır
		state.munitions[munition_id] = 99
	return state


func _open(mission_id := "", uid := "", difficulty_id := "", origin := "") -> Node:
	SceneFlow.go_to_preparation(self, _catalog, mission_id, uid, difficulty_id, origin)
	for i in 3:
		await process_frame
	return current_scene


## Hazırlık her zaman Görev Hazırlığı ekranını açar.
func _routing() -> void:
	SaveService.save(_state())
	var screen: Node = await _open("sample_standard", "ac_1")
	_check("Görev Hazırlığı açılır", screen.scene_file_path == SceneFlow.BRIEFING_PATH, screen.scene_file_path)


## Gelen görev, uçak ve zorluk seçili; uçak verilmezse veya hazır değilse ilk hazır uçak.
func _initial() -> void:
	SaveService.save(_state())
	var before := FileAccess.get_file_as_string(SAVE)
	var screen: Node = await _open("sample_complex", "ac_4", "hard")
	_check("gelen görev, uçak ve zorluk seçili", screen.mission_id == "sample_complex" and screen.aircraft_uid == "ac_4"
		and screen.difficulty_id == "hard" and screen.difficulty_buttons["hard"].button_pressed
		and screen.mission_picker.get_item_metadata(screen.mission_picker.selected) == "sample_complex", null)
	var heavy: Dictionary = _catalog.get_aircraft("uav_akinci")
	_check("ekipman kartları uçağın ekipmanıyla aynı", screen.munition_rows.keys() == heavy["equipment_ids"], screen.munition_rows.keys())
	_check("kapasite yuva sayısını gösterir", screen.capacity_bar.get_value_text() == "0/%d" % int(heavy["game_stats"]["equipment_slots"]),
		screen.capacity_bar.get_value_text())
	_check("uçak listesinde yalnız hazır uçaklar", screen.aircraft_picker.item_count == 4, screen.aircraft_picker.item_count)
	_check("açıklama ve derece katalogdan", screen.description_label.text == _catalog.get_mission("sample_complex")["description"]
		and screen.grade_chip.get_text() == Texts.t("mission_center.grade_medium"), null)
	var plain: Node = await _open("sample_standard")
	_check("uçak verilmezse ilk hazır uçak", plain.aircraft_uid == "ac_1" and plain.notice == "", plain.aircraft_uid)
	var repairing: Node = await _open("sample_standard", "ac_2")
	_check("bakımdaki uçak istenirse ilk hazır uçak ve bildirim", repairing.aircraft_uid == "ac_1"
		and repairing.notice == Texts.t("briefing.not_ready"), repairing.aircraft_uid)
	var defaults: Node = await _open("yok", "", "yok")
	_check("geçersiz görev ve zorlukta başlangıç değerleri", defaults.mission_id == str(_catalog.settings["start_mission_id"])
		and defaults.difficulty_id == str(_catalog.settings["start_difficulty_id"]), [defaults.mission_id, defaults.difficulty_id])
	_check("açılış kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)


## Adet, Doldur, kapasite sınırı ve sıfır ekipman (eski hazırlık ekranının kurallarıyla aynı).
func _equipment() -> void:
	SaveService.save(_state())
	var screen: Node = await _open("sample_standard", "ac_1")
	var slots := int(_catalog.get_aircraft("uav_tb2")["game_stats"]["equipment_slots"])
	_check("sıfır ekipman: başlatma gerekçeyle kapalı", screen.start_button.disabled
		and screen.start_button.get_block_reason() == Texts.t("prep.need_one")
		and screen.validation_label.text == Texts.t("prep.need_one") and screen.start_reason_label.visible, null)
	_check("eksi sıfırda kapalı", screen.munition_rows["light"]["minus"].disabled, null)
	screen.munition_rows["standard"]["plus"].pressed.emit()
	screen.munition_rows["standard"]["plus"].pressed.emit()
	_check("artı adet ekler, kapasite ve bedel güncellenir", screen.loadout == {"standard": 2}
		and screen.capacity_bar.get_value_text() == "4/%d" % slots
		and screen.cost_value.text == Texts.t("briefing.cost_value", ["40"]) and not screen.start_button.disabled, screen.loadout)
	screen.munition_rows["light"]["fill"].pressed.emit()
	_check("Doldur kalan kapasiteyi doldurur", screen.loadout == {"standard": 2, "light": slots - 4}
		and LoadoutRules.total_cost(screen.loadout, _catalog) == slots, screen.loadout)
	_check("tam kapasitede artı gerekçeyle kapalı", screen.munition_rows["light"]["plus"].disabled
		and screen.munition_rows["light"]["plus"].get_block_reason() == Texts.t("briefing.full")
		and screen.munition_rows["standard"]["fill"].disabled, null)
	screen.change_count("light", 1)
	_check("tam kapasitede ekleme yok sayılır", int(screen.loadout["light"]) == slots - 4, screen.loadout)
	screen.munition_rows["standard"]["minus"].pressed.emit()
	_check("eksi adet çıkarır", int(screen.loadout["standard"]) == 1, screen.loadout)
	_check("uyumsuz ekipman eklenmez", not screen.can_add("heavy"), null)
	var recon: Node = await _open("sample_survey", "ac_1")
	_check("keşifte mühimmatsız başlatılabilir, bilgi yazılır", not recon.start_button.disabled
		and recon.validation_label.text == Texts.t("prep.recon_no_ammo"), recon.validation_label.text)
	recon.set_mission("sample_standard")
	_check("görev saldırıya değişince sıfır ekipman yine engeller", recon.start_button.disabled, null)
	var state := _state()
	var unarmed: String = state.add_aircraft(_catalog, "uav_global_hawk")["uid"]
	SaveService.save(state)
	var strike: Node = await _open("sample_standard", unarmed)
	_check("silahsız uçak saldırı görevine çıkamaz, nedeni yazılır", strike.aircraft_uid == unarmed and strike.munition_rows.is_empty()
		and strike.start_button.disabled and strike.start_button.get_block_reason() == Texts.t("prep.unarmed_aircraft"),
		strike.start_button.get_block_reason())
	strike.set_mission("sample_survey")
	_check("silahsız uçak keşif görevine çıkar", strike.aircraft_uid == unarmed and not strike.start_button.disabled, strike.start_button.get_block_reason())


## Depo sınırı (KURALLAR §72): depoda olmayan mühimmat yüklenemez; kredi yüklemeyi etkilemez.
func _stock() -> void:
	var state := _state()
	state.credits = 50
	state.munitions["standard"] = 2
	SaveService.save(state)
	var screen: Node = await _open("sample_standard", "ac_1")
	screen.fill_with("standard")
	_check("depodaki kadar eklenir", screen.loadout == {"standard": 2}, screen.loadout)
	# BİLGİ-1d: kartın ikinci satırı hasar, menzil ve güdümü yazar; ipucu güdümü açıklar.
	var std: Dictionary = screen.catalog.get_munition("standard")["game_stats"]
	_check("kartta hasar, menzil ve güdüm yazar", screen.munition_rows["standard"]["facts"].text == Texts.t("briefing.munition_facts",
		[int(std["damage"]), str(int(std["range"])), Texts.t("briefing.guidance_" + str(std["guidance"]))])
		and screen.munition_rows["standard"]["facts"].tooltip_text.contains(Texts.t("logistics.m_guidance_" + str(std["guidance"]))),
		screen.munition_rows["standard"]["facts"].text)
	_check("kartta depoda kalan yazar: 0", screen.munition_rows["standard"]["caption"].text.ends_with(Texts.t("briefing.in_depot", [0]))
		and screen.munition_rows["light"]["caption"].text.ends_with(Texts.t("briefing.in_depot", [99])), screen.munition_rows["standard"]["caption"].text)
	_check("depoda kalmadı gerekçesi", screen.munition_rows["standard"]["plus"].get_block_reason() == Texts.t("briefing.no_stock"), null)
	_check("kredi azken de depodaki hafif yüklenir", screen.can_add("light"), null)


## Uçak değişince ekipman kartları ve taslak yükleme yeni kurallara göre yenilenir, oyuncuya bildirilir.
func _aircraft_change() -> void:
	SaveService.save(_state())
	var screen: Node = await _open("sample_standard", "ac_4")
	screen.fill_with("heavy")
	_check("Akıncı ağır mühimmatla dolar", int(screen.loadout.get("heavy", 0)) == 12, screen.loadout)
	for i in screen.aircraft_picker.item_count:
		if screen.aircraft_picker.get_item_metadata(i) == "ac_1":
			screen.aircraft_picker.select(i)
			screen.aircraft_picker.item_selected.emit(i)
	_check("TB2'ye geçince uyumsuz ağır mühimmat çıkar ve bildirilir", screen.aircraft_uid == "ac_1" and screen.loadout.is_empty()
		and screen.toast.get_message() == Texts.t("briefing.loadout_adjusted")
		and screen.munition_rows.keys() == _catalog.get_aircraft("uav_tb2")["equipment_ids"], screen.loadout)
	screen.fill_with("light")
	screen.set_aircraft("ac_3")
	_check("aynı tipte yükleme korunur", int(screen.loadout.get("light", 0)) == 24 and screen.aircraft_uid == "ac_3", screen.loadout)
	_check("önizleme ve gövde seçili uçağı gösterir", screen.hull_bar.get_value_text() == "100/100"
		and screen.preview.title_label.text.begins_with(_catalog.get_aircraft("uav_tb2")["display_name"]), null)
	# Önizlemede kanat altı seçilen yüklemeyi gösterir (KURALLAR §42): büyükler içte, biçim mühimmata göre.
	screen.change_count("light", -2)
	screen.change_count("standard", 1)
	var rounds: Array = screen.preview._rounds
	var stage: Node3D = screen.preview.stage
	_check("önizleme yüklemeyi dizer: büyük (MAM-L) içte, sonra MAM-C", rounds.size() == LoadoutRulesCount.count(screen.loadout)
		and rounds[0] == "standard" and rounds[1] == "light"
		and (stage == null or stage.get_shown_shapes() == ["maml", "mamc", "mamc", "mamc"]), [rounds.slice(0, 3), stage != null])
	screen.change_count("standard", -1)
	screen.change_count("light", 2)


## Hava, gün saati ve zorluk: seçim grupları; gün saati eskisi gibi seçeneğe yazılır, zorluk etkisi gösterilir.
func _bonus() -> void:
	var actual := CatalogLoader.new()
	actual.load_all()
	var previous := _catalog
	_catalog = actual
	var state: RefCounted = FleetState.new_game(actual)
	state.best_scores = {"border_final": 500, "harbor_docks": 700}
	SaveService.save(state)
	var screen: Node = await _open("harbor_final", "ac_1", "normal")
	_check("finalin iki koşulu ve ödülü görünür", screen.difficulty_info.text.contains("+250")
		and screen.difficulty_info.text.contains("55") and screen.difficulty_info.text.contains("12"), screen.difficulty_info.text)
	screen.difficulty_buttons["hard"].pressed.emit()
	_check("zor seçiminde eşikler güncellenir", screen.difficulty_info.text.contains("+375")
		and screen.difficulty_info.text.contains("65") and screen.difficulty_info.text.contains("10"), screen.difficulty_info.text)
	screen.state.best_scores["harbor_final"] = 800
	screen._show_difficulty_info()
	_check("tekrarda ek kredi vaat edilmez", screen.difficulty_info.text == Texts.t("prep.bonus_replay"), screen.difficulty_info.text)
	_catalog = previous


func _environment() -> void:
	SaveService.save(_state())
	var screen: Node = await _open("sample_standard", "ac_1")
	_check("hava seçenekleri katalogdan ve rastgele; rastgele seçili gelir", screen.weather_buttons.size() == _catalog.get_all_weather().size() + 1
		and screen.weather_buttons["random"].button_pressed and screen.weather_id == "random"
		and screen.summary_label.text.contains("Rastgele"), screen.summary_label.text)
	screen.weather_buttons["fog"].pressed.emit()
	_check("hava seçilir", screen.weather_id == "fog" and screen.summary_label.text.contains("Sisli"), screen.summary_label.text)
	screen.daytime_buttons["evening"].pressed.emit()
	_check("gün saati seçeneğe yazılır", screen.daytime_id == "evening" and OptionsService.load_daytime("") == "evening", null)
	screen.difficulty_buttons["hard"].pressed.emit()
	var hard: Dictionary = _catalog.get_difficulty("hard")
	_check("zorluk etkisi yazılır", screen.difficulty_id == "hard" and screen.difficulty_info.text.begins_with(
		Texts.t("prep.difficulty_info", [int(hard["hit_chance_modifier"]), "x", "x"]).split("·")[0]), screen.difficulty_info.text)
	screen.set_mission("sample_basic")
	_check("savunmasız görevde zorluk etkisiz yazılır", screen.difficulty_info.text == Texts.t("prep.difficulty_none"), null)


## Hazır uçak yoksa boş durum, Hangar yönlendirmesi ve gerekçeli kapalı başlatma.
func _no_aircraft() -> void:
	var state := _state()
	for entry in state.aircraft:
		entry["repair_days"] = 1
	SaveService.save(state)
	var screen: Node = await _open("sample_standard")
	_check("hazır uçak yok: boş durum ve kapalı başlatma", screen.aircraft_uid == "" and screen.no_aircraft.visible
		and not screen.preview.visible and screen.start_button.get_block_reason() == Texts.t("briefing.blocked_no_aircraft"), null)
	_check("ekipman eklenemez", screen.munition_rows.is_empty() and not screen.can_add("light"), null)
	screen.no_aircraft.get_action_button().pressed.emit()
	for i in 3:
		await process_frame
	_check("boş durum eylemi Hangar'ı açar", current_scene.scene_file_path == SceneFlow.HANGAR_PATH, current_scene.scene_file_path)


## Geri ve Esc geldiği ekrana döner, seçimi korur.
func _back() -> void:
	SaveService.save(_state())
	var screen: Node = await _open("sample_complex", "ac_4", "", "missions")
	screen.back_button.activated.emit()
	for i in 3:
		await process_frame
	_check("Görev Merkezi'nden gelince görev seçili döner", current_scene.scene_file_path == SceneFlow.MISSION_CENTER_PATH
		and current_scene.mission_id == "sample_complex", current_scene.scene_file_path)
	screen = await _open("sample_complex", "ac_4", "", "hangar")
	screen.shell.back_requested.emit()
	for i in 3:
		await process_frame
	_check("Hangar'dan gelince uçak seçili döner", current_scene.scene_file_path == SceneFlow.HANGAR_PATH
		and current_scene.aircraft_uid == "ac_4", current_scene.scene_file_path)
	screen = await _open("sample_complex", "ac_4")
	screen._unhandled_input(_escape())
	for i in 3:
		await process_frame
	_check("Esc (kaynak yoksa) Komuta Merkezi'ne döner", current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH,
		current_scene.scene_file_path)


## 1280×720 ve 21:9: üç bölge çakışmaz, başlatma düğmesi ve beş ekipman kartı ekranda.
func _layout() -> void:
	SaveService.save(_state())
	var host := Control.new()
	root.add_child(host)
	var screen: Control = load(SceneFlow.BRIEFING_PATH).instantiate()
	screen.aircraft_uid = "ac_4"   # beş ekipmanlı uçak
	host.add_child(screen)
	for width in [1280.0, 2240.0]:
		host.size = Vector2(width, 720)
		for i in 3:
			await process_frame
		var label := "%dx720" % int(width)
		var view := Rect2(Vector2.ZERO, host.size)
		var left: Rect2 = screen.mission_picker.get_parent().get_parent().get_parent().get_parent().get_global_rect()
		var middle: Rect2 = screen.preview.get_parent().get_parent().get_global_rect()
		var right: Rect2 = screen.equipment_list.get_parent().get_parent().get_parent().get_global_rect()
		var start: Rect2 = screen.start_button.get_global_rect()
		_check(label + ": başlatma düğmesi ekranda", view.encloses(start) and start.size.y >= 30.0, start)
		_check(label + ": üç bölge çakışmaz", not left.intersects(middle) and not middle.intersects(right)
			and view.encloses(right) and right.end.y <= start.position.y, [left, middle, right])
		var last: Rect2 = screen.munition_rows["tolun"]["card"].get_global_rect()
		_check(label + ": beş ekipman kartı kaydırmadan görünür", screen.equipment_list.get_parent().get_global_rect().encloses(last), last)
	host.queue_free()
	await process_frame


## Görevi Başlat mevcut akışla görevi seçimlerle başlatır; tekrar komutu engellenir.
func _start() -> void:
	SaveService.save(_state())
	var screen: Node = await _open("sample_standard", "ac_4", "hard")
	screen.change_count("standard", 1)
	screen.weather_buttons["cloudy"].pressed.emit()
	screen.start_button.pressed.emit()
	_check("başlatma sonrası tekrar komutu engellenir", screen._starting, null)
	for i in 5:
		await process_frame
	var mission: Node = current_scene
	_check("görev seçimlerle başlar", mission.scene_file_path == SceneFlow.MISSION_PATH and mission.mission_id == "sample_standard"
		and mission.aircraft_uid == "ac_4" and mission.difficulty_id == "hard" and mission.weather_id == "cloudy"
		and mission.loadout == {"standard": 1}, [mission.scene_file_path, mission.get("loadout")])
	mission.set_process(false)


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
