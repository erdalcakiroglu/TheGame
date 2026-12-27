extends SceneTree
## UI-05 Görev Merkezi testleri (UI/UX v2.0 §22): görev kartları, harita görselleri, seçim, hazırlığa geçiş
## ve yerleşim. Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_mission_center.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const MissionMaps := preload("res://scripts/view3d/mission_maps.gd")
const TerrainModel := preload("res://scripts/view3d/terrain_model.gd")
const MapVariant := preload("res://scripts/view3d/map_variant.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

const MissionSave := preload("res://scripts/core/mission_save_service.gd")
const SAVE := "user://test_mission_center_save.json"
const OPTIONS := "user://test_mission_center_options.json"

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	MissionSave.path = "user://test_girit_sortie.json"
	OptionsService.path = OPTIONS
	_clean()
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	await _regions()
	await _graduation_trip()
	_clean()
	load("res://tests/fixed_balance.gd").pin_start(_catalog)
	Texts.load_locale(_catalog.language)
	_grades()
	_maps()
	await _cards()
	await _selection()
	await _actions()
	await _layout()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _graduation_trip() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.best_scores["training_graduation"] = 1
	SaveService.save(state)
	var center := await _open()
	_check("eksik eğitimle Girit açılmaz", not _catalog.is_mission_open("girit_recon", state.best_scores), null)
	for mission in _catalog.get_all_missions():
		if mission.category == "training":
			state.best_scores[mission.id] = 0
	SaveService.save(state)
	var result := {"mission_id":"training_graduation", "success":true, "score":0, "elapsed":120,
		"aircraft_id":"uav_tb2", "difficulty_id":"normal", "aircraft_uid":"ac_1"}
	SceneFlow.go_to_results(self,result,_catalog,{},"clear")
	for i in 3:
		await process_frame
	current_scene.to_base_button.activated.emit()
	for i in 30:
		await process_frame
		if current_scene != null and current_scene.name == "BriefingScreen":
			break
	_check("Mezuniyet Girit hazırlığını açar", current_scene != null and current_scene.mission_id == "girit_recon", current_scene)
	current_scene._go_back()
	for i in 5:
		await process_frame
	_check("Girit kartı seçili", current_scene.mission_id == "girit_recon" and current_scene.preview.texture != null, current_scene)
	# Harekâtı Sıfırla (KURALLAR §160): yalnız paket harekâtında; kayıt yokken kapalı, onayla kalıcı dünyayı siler.
	var hub := current_scene
	_check("serbest uçuşta sıfırlama düğmesi yok", not hub.reset_button.visible, null)
	hub.select("girit_strike")
	_check("harekâtta düğme görünür, kayıt yokken gerekçeyle kapalı", hub.reset_button.visible and hub.reset_button.disabled
		and hub.reset_button.get_block_reason() == Texts.t("mission_center.reset_nothing"), hub.reset_button.get_block_reason())
	hub.state.worlds["girit_strike"] = {"targets": {"carrier_1": {"hp": 0, "visible": true}}, "fog": {}}
	var kept: Array = [hub.state.day, hub.state.credits, hub.state.aircraft.size()]
	hub.select("girit_strike")
	_check("kayıt varken düğme açık", not hub.reset_button.disabled, hub.reset_button.get_block_reason())
	hub._on_reset_confirmed()
	var reloaded: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("onayla harekât dünyası silinir ve kaydedilir; gün, kredi, filo aynı", not hub.state.worlds.has("girit_strike")
		and not reloaded.worlds.has("girit_strike") and [reloaded.day, reloaded.credits, reloaded.aircraft.size()] == kept
		and hub.reset_button.disabled, [reloaded.worlds.keys(), kept])
	hub.select("girit_recon")
	current_scene.prepare_button.pressed.emit()
	for i in 6:
		await process_frame
	_check("Uçuşa hazır", not current_scene.start_button.disabled, current_scene.start_block_reason())
	current_scene.start_button.pressed.emit()
	for i in 15:
		await process_frame
	var scene := current_scene
	if scene == null or scene.get("_controller") == null:
		_check("Girit açıldı", false, scene)
		return
	# Girit uçuşu İHA ana üssünde, yerde başlar (KURALLAR §109).
	_check("Uçuş üste, yerde başladı", not scene._aircraft.is_airborne() and scene.terrain.dem != null, scene)
	_check("Üs var; serbest uçuşta yedi kara savunması ve bütün hedefler etkin (§159)", scene.world.base != null
		and scene._air_defenses.filter(func(d): return not d.is_onboard()).size() == 7
		and scene._air_defenses.all(func(d): return not d.is_dormant and not d.is_disabled)
		and scene._ground_objects.size() == 100, [scene._air_defenses.size(), scene._ground_objects.size()])
	_check("Lefka Ori yükseltilmiş yüksekliği (§140)", absf(scene.terrain.get_height(Vector2(7464,5754)) - 281.085) < 0.02, null)
	_check("Sınır eğitimin ardından açık", _catalog.is_mission_open("border_watch", state.best_scores), null)
	_check("Rota ve görev sayacı yok", scene._controller.route == null and not scene._hud._objectives_label.visible, null)
	scene._advance(0.1)
	_check("Uçuş kendiliğinden bitmez", not scene._controller.all_objectives_done() and scene.can_save(), null)
	_check("Uçuş kaydedildi", scene.save_mission(), null)
	var saved := MissionSave.read()
	if saved.status != "ok":
		_check("Uçuş okunamadı", false, saved.status)
		return
	SceneFlow.resume_mission(self, _catalog, saved.data)
	for frame in 15:
		await process_frame
	scene = current_scene
	_check("Serbest uçuş sürer", scene._controller.free_flight and scene.world.base != null, null)
	scene._hud.pause_menu.abandon_chosen.emit()
	for frame in 8:
		await process_frame
	var after: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("Serbest uçuş kariyeri değiştirmez", after.best_scores == state.best_scores and after.day == state.day and after.credits == state.credits, null)
	_check("Görev merkezine dönüldü", current_scene != null and current_scene.mission_id == "girit_recon" and not MissionSave.exists(), current_scene)


func _regions() -> void:
	var areas := []
	for id in ["border_watch", "border_river_watch", "border_pass_watch", "border_plateau_watch"]:
		var area := MissionMaps.mission_area(_catalog.get_mission(id))
		_check(id + " kendi kesimini gösterir", not area.is_empty() and not areas.has(area), area)
		areas.append(area)
	var state: RefCounted = FleetState.new_game(_catalog)
	for mission in _catalog.get_available_missions():
		if mission["category"] == "training":
			state.best_scores[mission["id"]] = 0
	state.best_scores["border_watch"] = 100
	SaveService.save(state)
	var center := await _open()
	var groups: Dictionary = center.section_grids
	_check("eğitim ve bölge sıralı", groups.keys() == ["training", "free_flight", "package_girit", "package_malta", "border_level_1", "harbor_level_2", "basin_level_3"], groups.keys())
	if groups.has("border_level_1") and groups.has("training"):
		var region: GridContainer = groups["border_level_1"]
		_check("altı eğitim ve sekiz harekât", groups["training"].get_child_count() == 6 and region.get_child_count() == 8, null)
		_check("bölge başlığında tamamlanan sayı", region.get_parent().get_child(region.get_index() - 1).text.contains("1/8"), null)
		_check("açık harekât seçili", center.mission_id == "border_raid", center.mission_id)
		_check("bölge sütunları uyumlu", region.columns == center.card_grid.columns, region.columns)
		await process_frame
		var heading: Control = region.get_parent().get_child(region.get_index() - 1)
		var viewport_rect: Rect2 = center._scroll.get_global_rect()
		_check("ilk satır seçilince bölge başlığı ve kart görünür", viewport_rect.encloses(heading.get_global_rect())
			and viewport_rect.encloses(center.cards[center.mission_id].get_global_rect()), viewport_rect)


	center.select("harbor_beacon")
	_check("final öncesinde kıyı kilitli", center.prepare_button.disabled, null)
	_check("kıyıda açıklama sol altta", center._legend_back.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN, null)
	center.state.legacy_level_two = true
	center.select("harbor_beacon")
	_check("eski seviye hakkı ilk kıyı görevini açar", not center.prepare_button.disabled, null)
	center.select("harbor_shore")
	_check("eski seviye hakkı keşif koşulunu atlamaz", center.prepare_button.disabled, null)
	_check("kıyı grubunda sekiz harekât", groups["harbor_level_2"].get_child_count() == 8, groups.keys())
	center.state.best_scores["harbor_shore"] = 500
	center.select("harbor_islets")
	_check("Üç Ada açık", not center.prepare_button.disabled, null)
	center.select("harbor_channel")
	_check("Açık Deniz için keşif gerekir", center.prepare_button.disabled, null)
	center.state.best_scores["harbor_channel"] = 600
	center.select("harbor_ridge")
	_check("Açık Deniz sonrası Sırtın Ardında açılır", not center.prepare_button.disabled, null)
	center.select("harbor_airfield")
	_check("Kuzey Pisti keşfi bekler", center.prepare_button.disabled, null)
	center.state.best_scores["harbor_ridge"] = 600
	center.select("harbor_airfield")
	_check("Kuzey Pisti keşiften sonra açılır", not center.prepare_button.disabled, null)
	center.state.best_scores["harbor_airfield"] = 700
	center.select("harbor_docks")
	_check("Liman Işıkları açılır", not center.prepare_button.disabled, null)
	center.select("harbor_final")
	_check("final için liman keşfi gerekir", center.prepare_button.disabled, null)
	center.state.best_scores["harbor_docks"] = 700
	center.select("harbor_final")
	_check("keşif tamamlanınca final açılır", not center.prepare_button.disabled, null)
	center.select("basin_lake")
	_check("havza için kıyı finali gerekir", center.prepare_button.disabled, null)
	center.state.best_scores["harbor_final"] = 800
	center.select("basin_lake")
	_check("Turna Havzası sekiz görevle açılır", not center.prepare_button.disabled
		and groups["basin_level_3"].get_child_count() == 8, groups.keys())


func _clean() -> void:
	MissionSave.delete()
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## Geçmişi olan kayıt: ilk görev iki kez (bir başarı), en iyi puan 420.
func _sample_state() -> RefCounted:
	var state: RefCounted = FleetState.new_game(_catalog)
	var first := str(_catalog.get_available_missions()[0]["id"])
	state.history.append({"day": 1, "mission_id": first, "success": true, "score": 420, "aircraft_uid": "ac_1"})
	state.history.append({"day": 2, "mission_id": first, "success": false, "score": 0, "aircraft_uid": "ac_2"})
	state.best_scores[first] = 420
	return state


func _open(mission_id := "") -> Node:
	SceneFlow.go_to_mission_center(self, _catalog, mission_id)
	for i in 3:
		await process_frame
	return current_scene


## Görev derecesi veride ayrı alandır (KURALLAR: zorluk seçiminden ayrı); geçersiz değer reddedilir.
func _grades() -> void:
	var missing: Array = _catalog.get_scored_missions().filter(func(m): return not ["easy", "medium", "hard"].has(m.get("grade")))
	_check("her görevin derecesi var", missing.is_empty(), missing.map(func(m): return m["id"]))
	var bad: Dictionary = _catalog.get_available_missions()[0].duplicate(true)
	bad["grade"] = "extreme"
	_catalog.errors = PackedStringArray()
	_catalog._validate_mission(bad, "test")
	_check("geçersiz derece veri hatası verir", Array(_catalog.errors).any(func(e): return "grade" in e), _catalog.errors)
	_catalog.errors = PackedStringArray()


## Harita görseli: oyunun arazisinden 16:9 resim; üs ve görev bölgesi görüntü alanında.
func _maps() -> void:
	var settings := ViewSettings.read()
	var mission: Dictionary = MapVariant.mission_data(_catalog.get_available_missions()[0], settings)
	var map: Dictionary = MapVariant.map_data(_catalog.get_map(str(mission["map_id"])), settings)
	var model: RefCounted = TerrainModel.new()
	model.build(map, settings)
	var relief: Image = MissionMaps.relief_image(model)
	_check("kabartma haritası yükseklik örneği başına bir piksel", relief.get_size() == Vector2i(model.size, model.size), relief.get_size())
	var image: Image = MissionMaps.mission_image(relief, model.cell, map, mission)
	_check("görev görseli 16:9", image.get_size() == MissionMaps.SIZE, image.get_size())
	var rect: Rect2 = MissionMaps.view_rect(map, mission)
	var area: Dictionary = MissionMaps.mission_area(mission)
	var base := Vector2(map["spawn_points"][0]["position"][0], map["spawn_points"][0]["position"][1])
	var farthest := 0.0
	for spawn in mission["object_spawns"]:
		farthest = maxf(farthest, (area["center"] as Vector2).distance_to(Vector2(spawn["position"][0], spawn["position"][1])))
	_check("görev bölgesi bütün hedefleri kapsar", float(area["radius"]) > farthest, [area, farthest])
	_check("üs ve görev bölgesi görüntü alanında", rect.has_point(base) and rect.has_point(area["center"]), rect)
	_check("görüntü alanı haritanın içinde", Rect2(Vector2.ZERO, Vector2(map["world_size"][0], map["world_size"][1])).encloses(rect), rect)
	var pixel: Vector2 = (base - rect.position) / rect.size * Vector2(MissionMaps.SIZE)
	var color := image.get_pixelv(Vector2i(pixel))
	_check("üs noktasında pist rengi", color.is_equal_approx(UiTokens.ACCENT) or (color.g > color.r + 0.2 and color.b > 0.5), color)
	model.free_layout()
	var maps: Node = MissionMaps.new()
	root.add_child(maps)
	maps.render(_catalog, ["sample_basic"])
	_check("ekransız çalışmada arka plan çizimi yapılmaz", maps._tasks.is_empty() and MissionMaps.cache.is_empty(), null)
	maps.queue_free()


## Bütün görevler katalog sırasıyla, ad, harita · tür, derece ve en iyi puanla listelenir.
func _cards() -> void:
	SaveService.save(_sample_state())
	var before := FileAccess.get_file_as_string(SAVE)
	var center: Node = await _open()
	var missions: Array = _catalog.get_available_missions()
	_check("her görev için bir kart", center.cards.size() == missions.size() and center.cards.keys()
		== missions.map(func(m): return str(m["id"])), center.cards.keys())
	var wrong: Array = []
	for mission in missions:
		if center.cards[mission["id"]].get_title() != mission["display_name"]:
			wrong.append(mission["id"])
	_check("kart adları katalogla aynı", wrong.is_empty(), wrong)
	var first: Node = center.cards[missions[0]["id"]]
	var footer_texts: Array = first.footer.get_children().map(func(c): return c.get_text())
	_check("kartta derece ve en iyi puan", footer_texts == [Texts.t("mission_center.grade_" + str(missions[0]["grade"])),
		Texts.t("mission_center.card_best", [420])], footer_texts)
	var second_footer: Array = center.cards[missions[1]["id"]].footer.get_children().map(func(c): return c.get_text())
	_check("denenmemiş görevde 'Denenmedi'", second_footer.has(Texts.t("mission_center.card_new")), second_footer)
	_check("görsel gelmeden kartlar seçilebilir ve yer tutucu gösterir", not first.has_thumbnail() and first.get_block_reason() == "", null)
	var texture := ImageTexture.create_from_image(Image.create_empty(16, 9, false, Image.FORMAT_RGB8))
	center._on_map(str(missions[0]["id"]), texture)
	_check("gelen görsel karta ve önizlemeye konur", first.has_thumbnail() and center.preview.texture == texture
		and center.preview_note.text == "", null)
	_check("açılış kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)


## Seçim: kart ve ayrıntı aynı görevi gösterir; açıklama ve bilgiler katalogdan ve kayıttan gelir.
func _selection() -> void:
	SaveService.save(_sample_state())
	var before := FileAccess.get_file_as_string(SAVE)
	var missions: Array = _catalog.get_available_missions()
	var center: Node = await _open()
	_check("başta ilk görev seçili", center.mission_id == missions[0]["id"] and center.cards[missions[0]["id"]].selected, center.mission_id)
	_check("ilk görevin sonuçları", center.get_fact(Texts.t("mission_center.best")) == "420"
		and center.get_fact(Texts.t("mission_center.record")) == Texts.t("mission_center.record_value", [1, 2]),
		[center.get_fact(Texts.t("mission_center.best")), center.get_fact(Texts.t("mission_center.record"))])
	var last: Dictionary = missions[missions.size() - 1]
	center.cards[last["id"]]._gui_input(_click())
	await process_frame
	_check("tıklanan görev seçilir; ad ve açıklama katalogla aynı", center.mission_id == last["id"]
		and center.cards[last["id"]].selected and not center.cards[missions[0]["id"]].selected
		and center.name_label.text == last["display_name"] and center.description_label.text == last["description"],
		center.mission_id)
	var map: Dictionary = _catalog.get_map(str(last["map_id"]))
	_check("bilgiler: harita, süre, hedef sayısı", center.get_fact(Texts.t("mission_center.map")) == map["display_name"]
		and center.get_fact(Texts.t("mission_center.time_limit")) == Texts.t("mission_center.time_value",
			[roundi(float(last["time_limit_seconds"]) / 60.0)])
		and center.get_fact(Texts.t("mission_center.targets_" + str(last["objective"]))) == str(last["object_spawns"].size()), null)
	_check("denenmemiş görev", center.get_fact(Texts.t("mission_center.best")) == "—"
		and center.get_fact(Texts.t("mission_center.record")) == Texts.t("mission_center.record_none"), null)
	_check("derece ve tür etiketleri", center.grade_chip.get_text() == Texts.t("mission_center.grade_" + str(last["grade"]))
		and center.objective_chip.get_text() == Texts.t("mission_center.objective_" + str(last["objective"])), null)
	_check("görsel yokken bilgi notu", center.preview.texture == null and center.preview_note.text == Texts.t("mission_center.preparing"), null)
	var recon: Array = missions.filter(func(m): return m["objective"] == "recon")
	center.cards[recon[0]["id"]].grab_focus()
	await process_frame
	_check("klavye odağı kartı seçer; keşifte tespit noktası", center.mission_id == recon[0]["id"]
		and center.get_fact(Texts.t("mission_center.targets_recon")) != "", center.mission_id)
	_check("seçim kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)
	var preset: Node = await _open(str(missions[3]["id"]))
	_check("gelen görev kimliği seçili açılır", preset.mission_id == missions[3]["id"] and preset.cards[missions[3]["id"]].selected, null)
	var unknown: Node = await _open("yok")
	_check("bilinmeyen görev kimliğinde ilk görev seçilir", unknown.mission_id == missions[0]["id"], unknown.mission_id)


## Göreve Hazırla görev seçili hazırlığı açar (oyunu başlatmaz); geri ve Esc Komuta Merkezi'ne döner.
func _actions() -> void:
	SaveService.save(_sample_state())
	var mission_id := str(_catalog.get_available_missions()[2]["id"])
	var center: Node = await _open(mission_id)
	center.prepare_button.pressed.emit()
	for i in 3:
		await process_frame
	_check("Göreve Hazırla görev seçili yeni hazırlığı açar", current_scene.scene_file_path == SceneFlow.BRIEFING_PATH
		and current_scene.mission_id == mission_id and current_scene.origin == "missions", current_scene.scene_file_path)
	center = await _open()
	center.shell.back_requested.emit()
	for i in 3:
		await process_frame
	_check("geri Komuta Merkezi'ne döner", current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, current_scene.scene_file_path)
	center = await _open()
	center._unhandled_input(_escape())
	for i in 3:
		await process_frame
	_check("Esc Komuta Merkezi'ne döner", current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, current_scene.scene_file_path)


## 1280×720 ve 21:9: kartlar ve ayrıntı çakışmaz, birincil eylem ekranda, 720p'de üç sütun.
func _layout() -> void:
	SaveService.save(_sample_state())
	var host := Control.new()
	root.add_child(host)
	var center: Control = load(SceneFlow.MISSION_CENTER_PATH).instantiate()
	host.add_child(center)
	for width in [1280.0, 2240.0]:
		host.size = Vector2(width, 720)
		for i in 3:
			await process_frame
		var label := "%dx720" % int(width)
		var screen := Rect2(Vector2.ZERO, host.size)
		var cards: Rect2 = center.card_grid.get_parent().get_global_rect()
		var details: Rect2 = center.name_label.get_parent().get_parent().get_global_rect()
		var button: Rect2 = center.prepare_button.get_global_rect()
		_check(label + ": birincil eylem ekranda", screen.encloses(button) and button.size.y >= 30.0, button)
		_check(label + ": kartlar ve ayrıntı çakışmaz", not cards.intersects(details) and screen.encloses(details), [cards, details])
		_check(label + ": önizleme görünür", center.preview.get_global_rect().size.y >= 150.0, center.preview.get_global_rect())
		if width == 1280.0:
			_check("720p'de üç sütun", center.card_grid.columns == 3, center.card_grid.columns)
	host.queue_free()
	await process_frame


func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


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
