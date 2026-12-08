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
	SaveService.save(FleetState.new_game(_catalog))
	_check("görev kaydı kariyer kaydının yanında, ayrı dosyada", MissionSaveService.file_path() == MISSION_SAVE,
		MissionSaveService.file_path())
	_file_rules()
	await _equivalence()
	await _restore_details()
	await _finish_removes_save()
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
	var payload := {"summary": {"mission_id": "first_sortie"}, "setup": {"seed": "9007199254740993"}, "state": {"value": 0.1 + 0.2}}
	_check("kayıt yazılır", MissionSaveService.write(payload) and MissionSaveService.exists(), null)
	var loaded: Dictionary = MissionSaveService.read()
	_check("okunur: ok", loaded["status"] == "ok" and loaded["data"]["summary"]["mission_id"] == "first_sortie", loaded["status"])
	_check("ondalık sayı birebir geri gelir", float(loaded["data"]["state"]["value"]) == 0.1 + 0.2, loaded["data"]["state"]["value"])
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
	SceneFlow.start_mission(self, _catalog, {"light": 4, "standard": 1}, "cloudy", "guarded_command", "ac_1", "normal")
	var scene: Node = await _wait_mission(null)
	_check("görev kurulur", scene != null and scene.can_save(), null)
	scene.set_process(false)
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
	_check("özet kartı dolu", at_save["summary"]["mission_id"] == "guarded_command" and at_save["summary"]["aircraft_name"] == "İHA-01"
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
			scene.altitude.set_level(1)
		400:
			scene.begin_attack(depot)
		700:
			scene.altitude.set_level(2)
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
	SceneFlow.start_mission(self, _catalog, {"light": 2}, "clear", "first_sortie", "ac_2", "easy")
	var scene: Node = await _wait_mission(null)
	scene.set_process(false)
	scene._clock.set_speed(1.0)
	var aircraft: Node2D = scene._aircraft
	var depot: Node2D = scene._find_ground_object("depot_01")
	aircraft.command_move(depot.position)
	for i in 300:
		_step(scene)
	scene.altitude.set_level(2)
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
	_check("yükseklik ve kademe korunur", resumed.altitude.level == 2 and is_equal_approx(resumed.altitude.altitude, 300.0),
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
	SceneFlow.start_mission(self, _catalog, {"light": 1}, "clear", "first_sortie", "ac_3", "easy")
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
