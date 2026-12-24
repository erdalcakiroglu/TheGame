extends SceneTree
## SAVE-01 testleri: görev kaydının çekirdeği. Asıl ölçüt eşdeğerliktir: "kaydet → yeni sahnede yükle → oynat"
## sonucu, hiç kesilmeden oynatılan görevle birebir aynı olmalıdır (uçuş, savunma, zarlar, sis, yoldaki mühimmat).
## Ayrıca dosya güvenliği (bozuk kayıt, değişmiş oyun verisi, sürüm) ve kariyer kaydına dokunulmaması denenir.
## Gerçek kayda ve ayarlara dokunmaz.
##   godot --headless --path . --script tests/test_mission_save.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const MissionSaveService := preload("res://scripts/core/mission_save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")

const SAVE := "user://test_msave_save.json"
const MISSION_SAVE := "user://mission_test_msave_save.json"
const OPTIONS := "user://test_msave_options.json"
const SAVE_STEP := 600      # 60 oyun saniyesi
const TOTAL_STEPS := 1300   # 130 oyun saniyesi
const TEST_SEED := 4242

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	OptionsService.forced_language = "tr"
	_clean()
	await process_frame
	root.size = Vector2i(1280, 720)
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	load("res://tests/fixed_balance.gd").pin_scenarios(_catalog)
	# Sabit seed: senaryodaki uçağın savunmadan sağ çıkıp çıkmaması saate bağlı kalmasın.
	_catalog.settings["mission_seed"] = TEST_SEED
	SaveService.save(FleetState.new_game(_catalog))
	_check("görev kaydı kariyer kaydının yanında, ayrı dosyada", MissionSaveService.file_path() == MISSION_SAVE,
		MissionSaveService.file_path())
	_file_rules()
	await _equivalence()
	await _restore_details()
	await _finish_removes_save()
	await _interface()
	await _autosave()
	await _sortie_message()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS, MISSION_SAVE, MISSION_SAVE + ".bak",
			MISSION_SAVE + ".tmp", "user://last_mission_log.json.tmp"]:
		DirAccess.remove_absolute(path)


# --- Dosya kuralları -----------------------------------------------------------------------------------------

func _file_rules() -> void:
	_check("kayıt yokken: none", MissionSaveService.read()["status"] == "none" and not MissionSaveService.exists(),
		MissionSaveService.read()["status"])
	var payload := {"summary": {"mission_id": "sample_basic"}, "setup": {"seed": "9007199254740993"}, "state": {"value": 0.1 + 0.2}}
	_check("kayıt yazılır", MissionSaveService.write(payload) and MissionSaveService.exists(), null)
	var loaded: Dictionary = MissionSaveService.read()
	_check("okunur: ok", loaded["status"] == "ok" and loaded["data"]["summary"]["mission_id"] == "sample_basic", loaded["status"])
	_check("ondalık sayı birebir geri gelir", float(loaded["data"]["state"]["value"]) == 0.1 + 0.2, loaded["data"]["state"]["value"])
	var numbers: Array = []
	var generator := RandomNumberGenerator.new()
	generator.seed = 7
	for i in 2000:
		numbers.append(generator.randf() * pow(10.0, generator.randi_range(-6, 6)))
	MissionSaveService.write({"summary": {}, "setup": {}, "state": {"numbers": numbers}})
	_check("2000 ondalık sayı son bitine kadar aynı geri gelir", MissionSaveService.read()["data"]["state"]["numbers"] == numbers, null)
	MissionSaveService.write(payload)
	_check("64 bit değer metin olarak korunur", str(loaded["data"]["setup"]["seed"]).to_int() == 9007199254740993,
		loaded["data"]["setup"]["seed"])
	_check("geçici dosya kalmaz", not FileAccess.file_exists(MISSION_SAVE + ".tmp"), null)
	MissionSaveService.forced_catalog_hash = "baska-veri"
	_check("oyun verisi değişmişse yüklenmez: catalog", MissionSaveService.read()["status"] == "catalog", MissionSaveService.read()["status"])
	MissionSaveService.forced_catalog_hash = ""
	_check("özet gerçek veri dosyalarından", MissionSaveService.catalog_hash().length() == 64
		and MissionSaveService.catalog_hash() == MissionSaveService.catalog_hash(), MissionSaveService.catalog_hash())
	var text := FileAccess.get_file_as_string(MISSION_SAVE)
	_write_raw(text.replace("\"save_version\":1", "\"save_version\":99"))
	_check("başka kayıt sürümü yüklenmez: version", MissionSaveService.read()["status"] == "version", MissionSaveService.read()["status"])
	_write_raw("{bozuk")
	_check("bozuk dosya: corrupt", MissionSaveService.read()["status"] == "corrupt" and MissionSaveService.read()["error"] != "",
		MissionSaveService.read())
	_write_raw("{\"save_version\":1,\"summary\":{},\"setup\":{}}")
	_check("eksik bölüm: corrupt", MissionSaveService.read()["status"] == "corrupt", MissionSaveService.read()["status"])
	MissionSaveService.delete(true)
	_check("silinirken yedek alınabilir", not MissionSaveService.exists() and FileAccess.file_exists(MISSION_SAVE + ".bak"), null)
	DirAccess.remove_absolute(MISSION_SAVE + ".bak")


func _write_raw(text: String) -> void:
	var file := FileAccess.open(MISSION_SAVE, FileAccess.WRITE)
	file.store_string(text)
	file.close()


# --- Eşdeğerlik ----------------------------------------------------------------------------------------------

## Kesintisiz görev ile "60. saniyede kaydet, yeni sahnede yükle" aynı komutlarla aynı yere varmalıdır.
func _equivalence() -> void:
	var career_before := FileAccess.get_file_as_string(SAVE)
	Engine.time_scale = 0.0   # sahne kurulurken geçen gerçek kareler oyunu ilerletmesin: senaryo her seferinde aynı başlar
	SceneFlow.start_mission(self, _catalog, {"light": 4, "standard": 1}, "cloudy", "sample_complex", "ac_1", "normal")
	var scene: Node = await _wait_mission(null)
	_check("görev kurulur", scene != null and scene.can_save(), null)
	scene.set_process(false)
	Engine.time_scale = 1.0
	scene._clock.set_speed(1.0)
	for step in SAVE_STEP:
		_play(scene, step)
	_check("kayıt anında görev sürüyor ve uçak havada", scene.can_save() and scene._aircraft.is_airborne(),
		[scene._controller.status, scene._aircraft.phase])
	_check("kayıt anında en az bir savunma uçağı izliyor ya da devriye yol almış",
		scene._air_defenses.any(func(d): return d.is_tracking or d.to_save()["patrol_travelled"] > 0.0), null)
	_check("görev kaydedilir", scene.save_mission() and MissionSaveService.exists(), null)
	var at_save: Dictionary = scene.capture()
	_check("kaydetmek kariyer kaydına dokunmaz", FileAccess.get_file_as_string(SAVE) == career_before, null)
	_check("özet kartı dolu", at_save["summary"]["mission_id"] == "sample_complex" and at_save["summary"]["aircraft_name"] == "İHA-01"
		and absf(at_save["summary"]["elapsed"] - 60.0) < 1.0 and at_save["summary"]["targets_total"] == 3, at_save["summary"])
	# Kesintisiz kol
	var stopped_a := _play_rest(scene)
	var straight: Dictionary = scene.capture()
	# Yüklenen kol: yeni sahne, dosyadan
	var loaded: Dictionary = MissionSaveService.read()
	_check("kayıt okunur", loaded["status"] == "ok", loaded["error"])
	SceneFlow.resume_mission(self, _catalog, loaded["data"])
	var resumed: Node = await _wait_mission(scene)
	_check("görev kayıttan açılır", resumed != null and resumed != scene, null)
	resumed.set_process(false)
	_check("yüklenen görev duraklatılmış açılır", resumed._clock.is_paused() and resumed._clock.elapsed == float(at_save["state"]["clock"]["elapsed"]),
		[resumed._clock.multiplier, resumed._clock.elapsed])
	_check("yükleme anındaki durum kayıttakiyle aynı", _same(_state_of(resumed.capture()), _state_of(at_save)),
		_difference(_state_of(resumed.capture()), _state_of(at_save)))
	_check("yüklemek kariyer kaydına dokunmaz", FileAccess.get_file_as_string(SAVE) == career_before, null)
	resumed._clock.set_speed(1.0)
	var stopped_b := _play_rest(resumed)
	var after_load: Dictionary = resumed.capture()
	_check("iki kol aynı adımda durur", stopped_a == stopped_b, [stopped_a, stopped_b])
	_check("EŞDEĞERLİK: yüklenip oynatılan görev kesintisiz görevle birebir aynı", _same(_state_of(after_load), _state_of(straight)),
		_difference(_state_of(after_load), _state_of(straight)))
	var aircraft: Node2D = resumed._aircraft
	_check("senaryo gerçekten oynandı: mühimmat harcandı ve zar atıldı", not aircraft.get_used_ammo().is_empty()
		and after_load["state"]["random"]["combat"]["state"] != at_save["state"]["random"]["combat"]["state"]
		or after_load["state"]["random"]["defense"]["state"] != at_save["state"]["random"]["defense"]["state"],
		[aircraft.get_used_ammo(), after_load["state"]["random"]])
	resumed.queue_free()
	await process_frame


## Senaryo: adım numarasına bağlı sabit komutlar (iki kolda da aynı).
func _play(scene: Node, step: int) -> void:
	var aircraft: Node2D = scene._aircraft
	var command: Node2D = scene._find_ground_object("command_01")
	var depot: Node2D = scene._find_ground_object("depot_01")
	match step:
		0:
			aircraft.command_move(depot.position)
		150:
			scene.altitude.set_level(2)
		400:
			scene.begin_attack(depot)
		700:
			scene.altitude.set_level(3)
		800:
			scene.begin_attack(command)
		1100:
			aircraft.command_move(aircraft.get_base_position())
	for game_step in scene._clock.steps(0.1 / maxf(1.0, scene._clock.multiplier)):
		scene._advance(game_step)


## Kayıt adımından sonrasını oynatır; görev biterse durur. Durduğu adımı verir.
func _play_rest(scene: Node) -> int:
	for step in range(SAVE_STEP, TOTAL_STEPS):
		if scene._controller.status != scene._controller.Status.RUNNING or scene._aircraft.is_disabled:
			return step
		_play(scene, step)
	return TOTAL_STEPS


## Karşılaştırılan kısım: oyun durumu. Özetteki kayıt saati ve duraklatma/hız (oyuncu seçimi) dışarıda kalır.
func _state_of(capture: Dictionary) -> Dictionary:
	var state: Dictionary = (capture["state"] as Dictionary).duplicate(true)
	(state["clock"] as Dictionary).erase("last_running")
	state.erase("speed_before_replacement")
	state.erase("view")   # kamera gerçek kare süresiyle hareket eder; oyun durumu değildir
	state.erase("log")   # yüklenen kolda fazladan "göreve dönüldü" ve hız satırları olur
	return state


func _same(a: Variant, b: Variant) -> bool:
	return JSON.stringify(a, "", true, true) == JSON.stringify(b, "", true, true)


## İlk farklı alanın yolu ve iki değeri (hata iletisi için).
func _difference(a: Variant, b: Variant, at := "") -> String:
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		for key in a:
			if not (b as Dictionary).has(key):
				return "%s/%s: yalnız birinde" % [at, key]
			var inner := _difference(a[key], b[key], "%s/%s" % [at, key])
			if inner != "":
				return inner
		return ""
	if typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY and (a as Array).size() == (b as Array).size():
		for i in (a as Array).size():
			var inner := _difference(a[i], b[i], "%s[%d]" % [at, i])
			if inner != "":
				return inner
		return ""
	return "" if _same(a, b) else "%s: %s ≠ %s" % [at, str(a).left(80), str(b).left(80)]


# --- Geri kurulan ayrıntılar ---------------------------------------------------------------------------------

func _restore_details() -> void:
	SceneFlow.start_mission(self, _catalog, {"light": 2}, "clear", "sample_basic", "ac_2", "easy")
	var scene: Node = await _wait_mission(null)
	scene.set_process(false)
	scene._clock.set_speed(1.0)
	var aircraft: Node2D = scene._aircraft
	var depot: Node2D = scene._find_ground_object("depot_01")
	aircraft.command_move(depot.position)
	for i in 300:
		_step(scene)
	scene.altitude.set_level(3)
	depot.visible = true
	depot.apply_damage(depot.max_hp)   # devre dışı hedef
	var radar: Node2D = scene._find_ground_object("radar_01")
	radar.apply_damage(1)
	# Yolda bir mühimmat varken kaydet
	aircraft.position = radar.position + Vector2(0, 150)
	scene.altitude.altitude = 300.0
	scene._combat.sight = null
	var shot: Dictionary = scene._combat.request_attack(aircraft, radar)
	_check("atış yapıldı ve mühimmat yolda", shot["ok"] and scene._combat.in_flight() == 1, shot)
	scene.camera_rig.set_inside(true)
	scene.camera_rig._inside_fov = 50.0
	var fogged_before: PackedByteArray = scene._fog.get_cells().duplicate()
	var was := {"position": aircraft.position, "hp": aircraft.hp, "energy": aircraft.energy, "radar_max": radar.max_hp}
	_check("kaydedilir", scene.save_mission(), null)
	var sounds: Array = []
	SceneFlow.resume_mission(self, _catalog, MissionSaveService.read()["data"])
	var resumed: Node = await _wait_mission(scene)
	resumed.set_process(false)
	resumed._sfx.played.connect(func(id: String): sounds.append(id))
	var plane: Node2D = resumed._aircraft
	_check("uçak aynı yerde, aynı kaynaklarla", plane.position.is_equal_approx(was["position"]) and plane.hp == was["hp"]
		and is_equal_approx(plane.energy, was["energy"]) and plane.display_name == "İHA-02", [plane.position, plane.energy])
	_check("harcanan mühimmat geri gelmez", plane.get_ammo("light") == 1 and plane.get_used_ammo() == {"light": 1},
		[plane.get_ammo("light"), plane.get_used_ammo()])
	_check("yükseklik ve kademe korunur", resumed.altitude.level == 3 and is_equal_approx(resumed.altitude.altitude, 300.0),
		[resumed.altitude.level, resumed.altitude.altitude])
	var depot2: Node2D = resumed._find_ground_object("depot_01")
	var radar2: Node2D = resumed._find_ground_object("radar_01")
	_check("devre dışı hedef devre dışı kalır, hasarlı hedef hasarını korur", depot2.is_disabled and depot2.hp == 0
		and radar2.hp == int(was["radar_max"]) - 1 and not radar2.is_disabled, [depot2.hp, radar2.hp])
	_check("keşfedilmiş hedef keşfedilmiş kalır", depot2.visible, null)
	_check("görev ilerlemesi korunur", resumed._controller.get_objective_progress() == Vector2i(1, 2),
		resumed._controller.get_objective_progress())
	_check("açılmış sis açık kalır", resumed._fog.get_cells() == fogged_before, null)
	_check("yoldaki mühimmat yolda", resumed._combat.in_flight() == 1, resumed._combat.in_flight())
	_check("olay günlüğü kayıttan sürer", resumed._event_log.count_of("mission_started") == 1
		and resumed._event_log.count_of("mission_resumed") == 1 and resumed._event_log.entries.size() > 2,
		resumed._event_log.entries.size())
	_check("3D görüntü kayıttaki hasarı gösterir", resumed.target_views["depot_01"].shown_state == 4,
		resumed.target_views["depot_01"].shown_state)
	_check("kamera kayıttaki görünümle açılır", resumed.camera_rig.inside and is_equal_approx(resumed.camera_rig._inside_fov, 50.0), [resumed.camera_rig.inside, resumed.camera_rig._inside_fov])
	_check("yüklemede ses çalmaz", sounds.is_empty() and not resumed._sfx.silent, sounds)
	resumed._clock.set_speed(1.0)
	resumed._combat.sight = null
	for i in 400:
		if resumed._combat.in_flight() == 0:
			break
		_step(resumed)
	_check("yoldaki mühimmat varır ve kayıttaki zarla sonuçlanır", resumed._combat.in_flight() == 0
		and radar2.hp == (int(was["radar_max"]) - 1 - int(_catalog.get_munition("light")["game_stats"]["damage"]) if shot["hit"] else int(was["radar_max"]) - 1)
		or radar2.is_disabled, [radar2.hp, shot["hit"]])
	# Uçak düşünce kayıt alınmaz
	plane.apply_damage(plane.max_hp)
	_check("uçak düştüyse kayıt alınmaz", not resumed.can_save() and not resumed.save_mission(), null)
	resumed.queue_free()
	await process_frame
	MissionSaveService.delete()


func _step(scene: Node) -> void:
	for game_step in scene._clock.steps(0.1 / maxf(1.0, scene._clock.multiplier)):
		scene._advance(game_step)


# --- Görev bitince kayıt silinir -----------------------------------------------------------------------------

func _finish_removes_save() -> void:
	SceneFlow.start_mission(self, _catalog, {"light": 1}, "clear", "sample_basic", "ac_3", "easy")
	var scene: Node = await _wait_mission(null)
	scene.set_process(false)
	_check("askı kaydı yazılır", scene.save_mission() and MissionSaveService.exists(), null)
	scene._controller.abandon()
	_check("görev bitince askı kaydı silinir", not MissionSaveService.exists(), null)
	_check("biten görev kaydedilemez", not scene.can_save(), null)
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline and current_scene == scene:
		await process_frame
	if current_scene != null:
		current_scene.queue_free()
	await process_frame


## Geçerli sahne `previous` dışında bir görev sahnesi olana kadar bekler.
func _wait_mission(previous: Node) -> Node:
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene != previous and current_scene.is_node_ready() \
				and current_scene.scene_file_path == SceneFlow.MISSION_PATH:
			await process_frame
			return current_scene
	return null


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)


# --- SAVE-02: arayüz ------------------------------------------------------------------------------------------

func _interface() -> void:
	SaveService.save(FleetState.new_game(_catalog))
	SceneFlow.start_mission(self, _catalog, {"light": 3}, "clear", "training_graduation", "ac_1", "easy")
	var scene: Node = await _wait_mission(null)
	scene.set_process(false)
	scene._clock.set_speed(1.0)
	scene._aircraft.command_move(scene._find_ground_object("depot_01").position)
	for i in 200:
		_step(scene)
	scene._aircraft.apply_damage(30)
	scene._combat.sight = null
	scene._aircraft.position = scene._find_ground_object("radar_01").position + Vector2(0, 150)
	scene._combat.request_attack(scene._aircraft, scene._find_ground_object("radar_01"))
	var hud: Node = scene._hud
	# Esc menüsü
	scene._aircraft.is_disabled = true
	hud.open_menu()
	_check("uçak düşmüşken Kaydet ve Çık gerekçeyle kapalı", hud.pause_menu.save_button.disabled
		and hud.pause_menu.save_button.get_block_reason() == Texts.t("save.blocked_down"), hud.pause_menu.save_button.get_block_reason())
	hud.pause_menu.close()
	scene._aircraft.is_disabled = false
	hud.open_menu()
	_check("Esc menüsünde Kaydet ve Çık açık", hud.pause_menu.visible and not hud.pause_menu.save_button.disabled
		and hud.pause_menu.save_button.text == "Kaydet ve Çık", hud.pause_menu.save_button.text)
	var career := FileAccess.get_file_as_string(SAVE)
	hud.pause_menu.save_exit_chosen.emit()
	var menu: Node = await _wait_scene(SceneFlow.MENU_PATH, scene)
	_check("Kaydet ve Çık: kayıt yazılır, ana menü açılır", menu != null and MissionSaveService.exists(), null)
	_check("kariyer kaydı değişmez", FileAccess.get_file_as_string(SAVE) == career, null)
	# Ana menü
	_check("ana menüde Göreve Devam Et ilk satırda ve görünür", menu.menu_buttons["resume_mission"].visible
		and menu.menu_buttons["resume_mission"].text == "Göreve Devam Et" and menu._first_item() == menu.menu_buttons["resume_mission"]
		and menu.menu_buttons["resume_mission"].get_index() == 0, menu.menu_buttons["resume_mission"].text)
	_check("satırın ipucunda görev ve uçak adı", menu.menu_buttons["resume_mission"].tooltip_text.contains("İHA-01")
		and menu.menu_buttons["resume_mission"].tooltip_text.contains(str(_catalog.get_mission("training_graduation")["display_name"])),
		menu.menu_buttons["resume_mission"].tooltip_text)
	# Komuta Merkezi
	SceneFlow.go_to_base(self, _catalog)
	var base: Node = await _wait_scene(SceneFlow.COMMAND_CENTER_PATH, menu)
	_check("Komuta Merkezi'nde askıdaki görev kartı", base.suspended_card.visible and base.suspended_title.text.contains("İHA-01")
		and base.suspended_detail.text.contains("Gövde 70/100") and base.suspended_detail.text.contains("Hedef 0/"),
		[base.suspended_title.text, base.suspended_detail.text])
	var day: int = base.state.day
	base._on_next_day()
	_check("askıdayken Sonraki Gün gerekçeyle kapalı", base.next_day_button.disabled and base.state.day == day
		and base.next_day_button.get_block_reason() == Texts.t("save.blocked"), base.next_day_button.get_block_reason())
	# Hazırlık ve tedarik
	SceneFlow.go_to_preparation(self, _catalog, "training_graduation", "ac_2")
	var prep: Node = await _wait_scene(SceneFlow.BRIEFING_PATH, base)
	prep.loadout = {"light": 1}
	prep._refresh()
	_check("askıdayken yeni görev başlatılamaz, neden yazılır", prep.start_block_reason() == Texts.t("save.blocked")
		and prep.start_button.disabled and prep.start_reason_label.text == Texts.t("save.blocked"), prep.start_block_reason())
	# Askıdayken satın alma açıktır ve anında teslim edilir (KURALLAR §176); Sonraki Gün kapalı kalır.
	var mission_save := FileAccess.get_file_as_string(MISSION_SAVE)
	var rich: RefCounted = SaveService.load_or_create(_catalog)["state"]
	rich.credits = 50000
	rich.munitions["standard"] = 0
	SaveService.save(rich)
	SceneFlow.go_to_logistics(self, _catalog, "market")
	var logistics: Node = await _wait_scene(SceneFlow.LOGISTICS_PATH, prep)
	var owned: int = logistics.state.aircraft.size()
	var waiting: int = logistics.state.deliveries.size() + logistics.state.munition_deliveries.size()
	var pack := int(_catalog.get_munition("standard")["supply"]["pack_size"])
	logistics.munition_id = "standard"
	logistics.refresh()
	_check("askıdayken sipariş özeti teslimi 'Hemen' gösterir", logistics.instant_delivery
		and logistics.get_order_value(Texts.t("logistics.delivery")) == Texts.t("logistics.delivery_now"), logistics.get_order_value(Texts.t("logistics.delivery")))
	logistics._on_order()
	logistics._on_order_munitions()
	logistics._on_next_day()
	var bought: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var new_uid := str(bought.aircraft[-1]["uid"])
	_check("askıdayken sipariş anında teslim edilir: uçak filoda, paket depoda, yolda bir şey yok", bought.aircraft.size() == owned + 1
		and bought.get_stock("standard") == pack and bought.deliveries.size() + bought.munition_deliveries.size() == waiting
		and bought.credits < 50000 and bought.mission_supply == {"munitions": {"standard": pack}, "aircraft": [new_uid]},
		[bought.aircraft.size(), bought.get_stock("standard"), bought.mission_supply])
	_check("askıdayken Sonraki Gün kapalı kalır", logistics.next_day_button.disabled and bought.day == day, bought.day)
	SceneFlow.go_to_menu(self)
	var supply_menu: Node = await _wait_scene(SceneFlow.MENU_PATH, logistics)
	supply_menu._on_item("resume_mission")
	var supplied: Node = await _wait_mission(null)
	supplied.set_process(false)
	var depot_before := int(JSON.parse_string(mission_save)["state"]["aircraft"]["depot"].get("standard", 0))
	_check("göreve dönünce yeni mühimmat hangar deposunda, yeni uçak yedek listesinde", supplied._aircraft.get_depot().get("standard", 0) == depot_before + pack
		and not supplied._roster.get_entry(new_uid).is_empty() and supplied._roster.block_reason(new_uid) == "",
		[supplied._aircraft.get_depot(), supplied._roster.entries.map(func(e): return e["uid"])])
	var again: Dictionary = supplied.capture()["state"]
	supplied._apply_fleet_supply(again["supply_applied"])
	_check("teslim bir kez işlenir: yeni kayıt aynı teslimi yeniden eklemez", supplied._aircraft.get_depot().get("standard", 0) == depot_before + pack
		and supplied._roster.entries.filter(func(e): return e["uid"] == new_uid).size() == 1, supplied._aircraft.get_depot())
	_write_file(SAVE, career)
	_write_file(MISSION_SAVE, mission_save)
	# Üsten bırakma = görev içinde bırakma
	SceneFlow.go_to_base(self, _catalog)
	base = await _wait_scene(SceneFlow.COMMAND_CENTER_PATH, supplied)
	base._on_abandon_confirmed()
	var results: Node = await _wait_scene(SceneFlow.DEBRIEFING_PATH, base)
	var after_base := FileAccess.get_file_as_string(SAVE)
	var state_base: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var plane: Dictionary = state_base.get_aircraft("ac_1")
	_check("üsten bırakma: sonuç ekranı, askı kaydı silinir", results != null and not MissionSaveService.exists(), null)
	_check("üsten bırakma: görev başarısız, uçak hasarla döner, onarım ödenir", state_base.history.size() == 1
		and not state_base.history[0]["success"] and int(plane["hp"]) == 70 and int(plane["repair_days"]) > 0
		and state_base.credits < int(JSON.parse_string(career)["credits"]), [state_base.history, plane, state_base.credits])
	_write_file(SAVE, career)
	_write_file(MISSION_SAVE, mission_save)
	SceneFlow.go_to_menu(self)
	menu = await _wait_scene(SceneFlow.MENU_PATH, results)
	menu._on_item("resume_mission")
	var resumed: Node = await _wait_mission(null)
	resumed.set_process(false)
	_check("ana menüden görev kaldığı yerden açılır", resumed != null and resumed._clock.is_paused() and resumed._aircraft.hp == 70
		and resumed._aircraft.get_used_ammo() == {"light": 1} and resumed._hud.get_message() == Texts.t("save.resumed"),
		[resumed._aircraft.hp, resumed._aircraft.get_used_ammo()])
	resumed._controller.abandon()
	_check("üsten bırakma ile görev içinde bırakma aynı kariyer kaydını verir", FileAccess.get_file_as_string(SAVE) == after_base,
		[FileAccess.get_file_as_string(SAVE).left(300), after_base.left(300)])
	results = await _wait_scene(SceneFlow.DEBRIEFING_PATH, resumed)
	# Bırakılınca engeller kalkar
	SceneFlow.go_to_base(self, _catalog)
	base = await _wait_scene(SceneFlow.COMMAND_CENTER_PATH, results)
	_check("askı yokken kart gizli, Sonraki Gün açık", not base.suspended_card.visible and not base.next_day_button.disabled, null)
	# Yüklenemeyen kayıt
	_write_file(MISSION_SAVE, mission_save)
	MissionSaveService.forced_catalog_hash = "baska-veri"
	SceneFlow.go_to_menu(self)
	menu = await _wait_scene(SceneFlow.MENU_PATH, base)
	_check("oyun verisi değişmişse kayıt kaldırılır ve oyuncuya söylenir", not menu.menu_buttons["resume_mission"].visible
		and not MissionSaveService.exists() and FileAccess.file_exists(MISSION_SAVE + ".bak")
		and menu.toast.get_message() == Texts.t("save.discarded_catalog"), menu.toast.get_message())
	MissionSaveService.forced_catalog_hash = ""
	# Yeni kariyer askıdaki görevi de siler
	_write_file(MISSION_SAVE, mission_save)
	SceneFlow.go_to_menu(self)
	menu = await _wait_scene(SceneFlow.MENU_PATH, menu)
	_check("kayıt geri gelince satır görünür", menu.menu_buttons["resume_mission"].visible, null)
	menu._on_new_career_confirmed()
	_check("yeni kariyer askıdaki görevi siler", not MissionSaveService.exists() and not menu.menu_buttons["resume_mission"].visible, null)
	menu.queue_free()
	await process_frame


func _write_file(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Geçerli sahne `previous` dışında, verilen dosyadan bir sahne olana kadar bekler.
func _wait_scene(path: String, previous: Node) -> Node:
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene != previous and current_scene.is_node_ready() \
				and current_scene.scene_file_path == path:
			await process_frame
			return current_scene
	return null


# --- SAVE-03: otomatik kayıt ----------------------------------------------------------------------------------

func _autosave() -> void:
	SaveService.save(FleetState.new_game(_catalog))
	MissionSaveService.delete()
	var interval := float(_catalog.settings["save_settings"]["autosave_seconds"])
	_check("otomatik kayıt aralığı veri dosyasında: 120 oyun saniyesi", interval == 120.0, interval)
	SceneFlow.start_mission(self, _catalog, {"light": 1}, "clear", "sample_basic", "ac_1", "easy")
	var scene: Node = await _wait_mission(null)
	scene.set_process(false)
	scene._clock.set_speed(1.0)
	var career := FileAccess.get_file_as_string(SAVE)
	var start: float = scene._clock.elapsed
	_check("görev başında kayıt alınmaz", not scene.autosave_if_due() and not MissionSaveService.exists(), null)
	while scene._clock.elapsed < start + interval - 1.0:
		_step(scene)
	_check("aralık dolmadan kayıt alınmaz", not scene.autosave_if_due() and not MissionSaveService.exists(), scene._clock.elapsed)
	while scene._clock.elapsed < start + interval:
		_step(scene)
	scene._aircraft.is_disabled = true
	_check("uçak düşmüşken otomatik kayıt atlanır", not scene.autosave_if_due() and not MissionSaveService.exists(), null)
	scene._aircraft.is_disabled = false
	scene._hud._set_message("")
	_check("aralık dolunca otomatik kayıt alınır", scene.autosave_if_due() and MissionSaveService.read()["status"] == "ok", null)
	_check("otomatik kayıt ekranda bildirilir", scene._hud.get_message() == Texts.t("save.autosaved"), scene._hud.get_message())
	var first: float = float(MissionSaveService.read()["data"]["state"]["clock"]["elapsed"])
	_check("kayıt o anki oyun zamanını taşır, kariyer kaydı değişmez", first == scene._clock.elapsed
		and FileAccess.get_file_as_string(SAVE) == career, [first, scene._clock.elapsed])
	_step(scene)
	_check("hemen ardından yeniden kaydetmez", not scene.autosave_if_due(), null)
	while scene._clock.elapsed < first + interval:
		_step(scene)
	_check("bir aralık sonra aynı yuvaya yeniden yazar", scene.autosave_if_due()
		and float(MissionSaveService.read()["data"]["state"]["clock"]["elapsed"]) == scene._clock.elapsed, null)
	# Zorla kapatma: sahne kayıt almadan atılır, görev son otomatik kayıttan sürer
	for i in 100:
		_step(scene)
	var saved: float = float(MissionSaveService.read()["data"]["state"]["clock"]["elapsed"])
	SceneFlow.resume_mission(self, _catalog, MissionSaveService.read()["data"])
	var resumed: Node = await _wait_mission(scene)
	resumed.set_process(false)
	_check("zorla kapatmadan sonra görev son otomatik kayıttan sürer", resumed._clock.elapsed == saved, [resumed._clock.elapsed, saved])
	_check("yüklenen görev hemen kayıt almaz, aralığı baştan sayar", not resumed.autosave_if_due(), null)
	resumed._controller.abandon()
	_check("görev bitince otomatik kayıt da silinir", not MissionSaveService.exists() and not resumed.autosave_if_due(), null)
	await _wait_scene(SceneFlow.DEBRIEFING_PATH, resumed)
	current_scene.queue_free()
	await process_frame


# --- Yedek uçak üsteyken hedefler tamam: kalkıp inme iletisi (KURALLAR §51) -----------------------------------

func _sortie_message() -> void:
	SaveService.save(FleetState.new_game(_catalog))
	SceneFlow.start_mission(self, _catalog, {"light": 1}, "clear", "sample_basic", "ac_1", "easy")
	var scene: Node = await _wait_mission(null)
	scene.set_process(false)
	scene._clock.set_speed(1.0)
	var hud: Node = scene._hud
	for obj in scene._ground_objects:
		obj.apply_damage(obj.max_hp)
	scene._aircraft.needs_sortie = true   # düşen uçağın yerine gelen yedek, üste hazır
	hud.show_message("Test iletisi")
	hud._process(0.0)
	_check("süren ileti örtülmez", hud.get_message() == "Test iletisi", hud.get_message())
	hud._set_message("")
	hud._process(0.0)
	_check("yedek üsteyken 'üsse dön' denmez, kalkıp inmesi söylenir", hud.get_message() == Texts.t("objectives.sortie_needed")
		and scene._controller.status == scene._controller.Status.RUNNING, hud.get_message())
	hud._set_message("")
	hud._process(0.0)
	_check("yedek üste bekledikçe ileti yeniden yazılır", hud.get_message() == Texts.t("objectives.sortie_needed"), hud.get_message())
	scene._controller.abandon()
	await _wait_scene(SceneFlow.DEBRIEFING_PATH, scene)
	# Olağan durum: uçak havadayken hedefler biter
	SaveService.save(FleetState.new_game(_catalog))
	SceneFlow.start_mission(self, _catalog, {"light": 1}, "clear", "sample_basic", "ac_1", "easy")
	var second: Node = await _wait_mission(null)
	second.set_process(false)
	second._clock.set_speed(1.0)
	second._aircraft.command_move(second._find_ground_object("depot_01").position)
	for i in 300:
		_step(second)
	for obj in second._ground_objects:
		obj.apply_damage(obj.max_hp)
	second._hud._process(0.0)
	_check("uçak havadayken eski ileti: üsse dön", second._aircraft.is_airborne()
		and second._hud.get_message() == Texts.t("objectives.done"), second._hud.get_message())
	second._controller.abandon()
	await _wait_scene(SceneFlow.DEBRIEFING_PATH, second)
	current_scene.queue_free()
	await process_frame
