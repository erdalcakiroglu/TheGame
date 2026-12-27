extends SceneTree
## Eğitim görevleri (KURALLAR §78): altı eğitim görevi sunulur, kariyer görevleri kapalıdır; eğitimler sırayla açılır;
## Görev Merkezi adımları açık liste olarak gösterir ve kilitli görevi hazırlatmaz. Gerçek kayda dokunmaz.
## Çalıştırma: godot --headless --path . --script tests/test_training.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")

const SAVE := "user://test_training_save.json"
const OPTIONS := "user://test_training_options.json"
const ORDER := ["training_flight", "training_recon", "training_strike", "training_standoff", "training_defense", "training_graduation"]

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
	Texts.load_locale(_catalog.language)
	var available: Array = _catalog.get_available_missions().map(func(m): return str(m["id"]))
	_check("altı eğitim görevi sırayla sunulur (ardından yirmi dört harekât)", available.slice(0, 6) == ORDER
		and available.slice(6) == ["girit_recon", "girit_strike", "malta_recon", "malta_strike", "border_watch", "border_raid", "border_river_watch", "border_bridges", "border_pass_watch", "border_pass_open", "border_plateau_watch", "border_final", "harbor_beacon", "harbor_shore", "harbor_islets", "harbor_channel", "harbor_ridge", "harbor_airfield", "harbor_docks", "harbor_final", "basin_lake", "basin_post", "basin_pass", "basin_valleys", "basin_supply", "basin_observatory", "basin_city", "basin_final"], available)
	_check("katalog yalnızca eğitimleri ve harekâtları içerir", _catalog.get_all_missions().size() == 34
		and _catalog.get_all_missions().all(func(m): return m["category"] in ["training", "operation"]), _catalog.get_all_missions().size())
	_check("her eğitimin adım listesi var", ORDER.all(func(id):
		return (_catalog.get_mission(id).get("steps", []) as Array).size() >= 4), null)
	_check("ilk eğitim açık, ikincisi kilitli", _catalog.is_mission_open(ORDER[0], {})
		and _catalog.mission_requirement(ORDER[1], {}) == ORDER[0] and not _catalog.is_mission_open(ORDER[1], {}), null)
	_check("önceki tamamlanınca sıradaki açılır", _catalog.is_mission_open(ORDER[1], {ORDER[0]: 150})
		and not _catalog.is_mission_open(ORDER[2], {ORDER[0]: 150}), null)
	_check("olmayan görev açık sayılmaz", not _catalog.is_mission_open("unknown_mission", {}), null)
	_check("ilk iki eğitim keşif (mühimmatsız), sonrakiler taarruz", ORDER.map(func(id): return str(_catalog.get_mission(id)["objective"]))
		== ["recon", "recon", "strike", "strike", "strike", "strike"], null)
	var bad := CatalogLoader.new()
	bad.load_all()
	_check("ayar yoksa bütün görevler sunulur", (func():
		bad.settings.erase("mission_settings")
		return bad.get_available_missions().size() == 34).call(), null)
	_guide()
	await _mission_center()
	await _briefing()
	await _in_mission()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


func _open(state: RefCounted, mission_id := "") -> Node:
	SaveService.save(state)
	SceneFlow.go_to_mission_center(self, _catalog, mission_id)
	for i in 3:
		await process_frame
	return current_scene


func _mission_center() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	var screen: Node = await _open(state)
	_check("Görev Merkezi: altı kart, ilk eğitim seçili", screen.cards.keys().slice(0, 6) == ORDER and screen.mission_id == ORDER[0],
		[screen.cards.keys(), screen.mission_id])
	_check("adımlar açık liste olarak yazılır", screen.description_label.text.contains(Texts.t("mission_center.steps_title"))
		and screen.description_label.text.contains("1. ") and screen.description_label.text.contains("5. "), screen.description_label.text)
	_check("açık görev hazırlanabilir", not screen.prepare_button.disabled, screen.prepare_button.get_block_reason())
	screen.select(ORDER[1])
	_check("kilitli görev hazırlanamaz, neden yazılır", screen.prepare_button.disabled and screen.prepare_button.get_block_reason()
		== Texts.t("mission_center.locked_reason", [str(_catalog.get_mission(ORDER[0])["display_name"])]), screen.prepare_button.get_block_reason())
	screen._on_prepare()
	await process_frame
	_check("kilitli görevde hazırlık açılmaz", current_scene == screen, current_scene.scene_file_path)
	state.best_scores[ORDER[0]] = 150
	screen = await _open(state)
	_check("ilk eğitim tamamlanınca sıradaki seçili ve açık", screen.mission_id == ORDER[1] and not screen.prepare_button.disabled, screen.mission_id)


func _briefing() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.best_scores[ORDER[0]] = 150
	SaveService.save(state)
	SceneFlow.go_to_preparation(self, _catalog, "unknown_mission", "", "", "missions")   # kapalı görev istenirse
	for i in 4:
		await process_frame
	var prep: Node = current_scene
	var listed: Array = []
	for i in prep.mission_picker.item_count:
		listed.append(str(prep.mission_picker.get_item_metadata(i)))
	_check("hazırlık yalnız açık eğitimleri listeler", listed == [ORDER[0], ORDER[1]], listed)
	_check("kapalı görev yerine sıradaki eğitim seçilir", prep.mission_id == ORDER[1], prep.mission_id)


## Görev içi adımlar (KURALLAR §79): koşul bir kez sağlanınca adım tamam kalır.
func _guide() -> void:
	var Guide := load("res://scripts/systems/training_guide.gd")
	var complete := true
	for id in ORDER:
		var m: Dictionary = _catalog.get_mission(id)
		var tasks: Array = m.get("tasks", [])
		if tasks.size() < 4 or (m.get("task_texts", []) as Array).size() != tasks.size() or tasks.back() != "returned" \
				or not tasks.all(func(t): return Guide.CONDITIONS.has(t)):
			complete = false
	_check("her eğitimin görev içi adımı ve aynı sayıda metni var", complete, null)
	var guide: RefCounted = Guide.new(["airborne", "all_spotted", "returned"])
	var seen: Array = []
	guide.task_completed.connect(func(i): seen.append(i))
	guide.update({})
	_check("başta hiçbir adım tamam değil, sıradaki ilk adım", guide.done == [false, false, false] and guide.current() == 0, guide.done)
	guide.update({"airborne": true})
	guide.update({"airborne": false})
	_check("sağlanan adım tamam kalır (koşul sonra bozulsa da)", guide.done == [true, false, false] and guide.current() == 1 and seen == [0], guide.done)
	guide.update({"returned": true})
	_check("sıra dışı tamamlanan adım da sayılır; sıradaki ilk eksik adımdır", guide.done == [true, false, true] and guide.current() == 1, guide.done)
	guide.update({"all_spotted": true})
	_check("hepsi tamamlanınca sıradaki yok", guide.current() == -1 and seen == [0, 2, 1], seen)
	var bad := CatalogLoader.new()
	bad.load_all()
	bad._validate_mission({"id": "x", "map_id": "island_01", "objective": "recon", "time_limit_seconds": 900, "object_spawns": [],
		"air_defense_spawns": [], "fog_zones": [], "tasks": ["fly_backwards"]}, "test")
	_check("bilinmeyen adım koşulu katalog hatasıdır", "\n".join(bad.errors).contains("fly_backwards"), bad.errors)


## İlk eğitim görev ekranında: adımlar HUD'da listelenir, kalkınca ilk adım işaretlenir; başarı koşulu değişmez.
func _in_mission() -> void:
	SaveService.save(FleetState.new_game(_catalog))
	var before: Node = current_scene
	SceneFlow.start_mission(self, _catalog, {}, "clear", ORDER[0], "ac_1")
	var overlay: Node = root.get_node_or_null("LoadingOverlay")
	_check("görev kurulmadan önce yükleme ekranı görünür: başlık ve görev adı (KURALLAR §81)", overlay != null and current_scene == before
		and overlay.title_label.text == Texts.t("loading.mission")
		and overlay.detail_label.text == str(_catalog.get_mission(ORDER[0])["display_name"]), overlay)
	var scene: Node = null
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline and scene == null:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
	for i in 3:
		await process_frame
	scene.set_process(false)
	_check("görev hazır olunca yükleme ekranı kalkar", root.get_node_or_null("LoadingOverlay") == null, null)
	var hud: Node = scene._hud
	var texts: Array = _catalog.get_mission(ORDER[0])["task_texts"]
	_check("eğitim görevinde adım rehberi kurulur, HUD dört adımı listeler", scene.guide != null and hud.task_labels.size() == 4
		and hud.task_labels[0].text == "[ ] " + str(texts[0]), hud.task_labels.map(func(l): return l.text))
	for game_step in scene._clock.steps(1.0):
		scene._advance(game_step)
	_check("uçak komut verilmeden kalkmaz: ilk adım bekler", not scene.guide.done[0] and scene.guide.current() == 0, scene.guide.done)
	scene._aircraft.command_move(scene._aircraft.get_base_position() + Vector2(350, 0).rotated(-PI / 4.0))
	var steps := 0
	while not scene.guide.done[0] and steps < 3000:
		for game_step in scene._clock.steps(0.1):
			scene._advance(game_step)
		steps += 1
	_check("kalkınca ilk adım işaretlenir, sıradaki adım ikincidir", scene.guide.done[0] and scene.guide.current() == 1
		and hud.task_labels[0].text.begins_with("[x] ") and hud.task_labels[1].text.begins_with("[ ] "), [steps, scene.guide.done])
	scene.altitude.set_level(0 if scene.altitude.level > 0 else 1)
	for game_step in scene._clock.steps(0.1):
		scene._advance(game_step)
	_check("yükseklik değişince o adım işaretlenir", scene.guide.done[1], scene.guide.done)
	_check("adımlar görevi bitirmez: görev sürüyor", scene._controller.status == scene._controller.Status.RUNNING, scene._controller.status)
	scene._controller.abandon()
	for i in 5:
		await process_frame


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
