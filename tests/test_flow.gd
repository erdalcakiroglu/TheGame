extends SceneTree
## Ekran akışı testi: menü → Komuta Merkezi → Hangar → hazırlık → (geri) Hangar → hazırlık → görev → sonuç.
## (Görev Merkezi yolu `test_ui_matrix.gd` uçtan uca testinde.) Çalıştırma:
##   godot --headless --path . --script tests/test_flow.gd

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

## Oyuncunun ayarları testi etkilemesin diye ayrı ayar dosyası.
const TEST_OPTIONS := "user://test_flow_options.json"

var _failed := 0
var _total := 0


func _init() -> void:
	SaveService.path = "user://test_save.json"   # gerçek kayda dokunma
	if FileAccess.file_exists(SaveService.path):
		DirAccess.remove_absolute(SaveService.path)
	OptionsService.path = TEST_OPTIONS
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	DirAccess.remove_absolute(TEST_OPTIONS)
	OptionsService.save_reduced_motion(true)
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	_check("menü açılır (oyunun ana sahnesi)", current_scene.scene_file_path == SceneFlow.MENU_PATH, current_scene.name)
	_check("menü yazıları dil dosyasından", menu.menu_buttons["continue"].text == Texts.t("menu2.start"), menu.menu_buttons["continue"].text)
	menu.menu_buttons["continue"].pressed.emit()
	var cc: Node = await _wait_new(menu)
	_check("menü → Komuta Merkezi", cc.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, cc.scene_file_path)
	_check("eski sahne kaldırıldı", not is_instance_valid(menu) or menu.is_queued_for_deletion(), [])
	cc.shell.get_nav_button("hangar").pressed.emit()
	var hangar: Node = await _wait_new(cc)
	_check("Komuta Merkezi → Hangar", hangar.scene_file_path == SceneFlow.HANGAR_PATH, hangar.scene_file_path)
	hangar.select("ac_2")
	var catalog: RefCounted = hangar.catalog
	catalog.settings["mission_settings"] = {"available_categories": ["career"]}   # eski görev listesi (KURALLAR §78)
	hangar.prepare_button.pressed.emit()
	var prep: Node = await _wait_new(hangar)
	_check("uçak seç → hazırlık ekranı", prep.scene_file_path == SceneFlow.BRIEFING_PATH and prep.aircraft_uid == "ac_2", prep.scene_file_path)
	_check("hazırlık, önceki ekranın kataloğunu kullanır", catalog != null and prep.catalog == catalog, [])
	prep._go_back()
	hangar = await _wait_new(prep)
	_check("geri → Hangar, uçak seçili", hangar.scene_file_path == SceneFlow.HANGAR_PATH and hangar.aircraft_uid == "ac_2", hangar.scene_file_path)
	hangar.prepare_button.pressed.emit()
	prep = await _wait_new(hangar)
	# Yeni kayıtta ilk görev keşif eğitimidir; keşifte boş yükleme serbesttir (KURALLAR §78).
	_check("keşif görevinde boş yükleme serbest", prep.mission_id == "training_flight" and not prep.start_button.disabled, prep.mission_id)
	prep.set_mission("training_strike")
	_check("start kapalı (silahlı görev, boş yükleme)", prep.start_button.disabled, prep.start_block_reason())
	prep.change_count("standard", 1)
	prep._on_start()
	var mission: Node = await _wait_new(prep)
	_check("hazırlık → görev sahnesi", mission.name == "MissionScene", mission.name)
	_check("görev: seçilen yükleme uygulandı", mission._aircraft.get_ammo("standard") == 1, [])
	_check("görev: seçilen uçak", mission._aircraft.display_name == "İHA-02" and mission.aircraft_uid == "ac_2", mission._aircraft.display_name)
	mission._controller.abandon()
	var result: Node = await _wait_new(mission)
	_check("sonuç ekranı uçak kimliğini taşır", result.scene_file_path == SceneFlow.DEBRIEFING_PATH
		and result.result["aircraft_uid"] == "ac_2", result.scene_file_path)
	DirAccess.remove_absolute(SaveService.path)
	print("\n%d test, %d başarısız" % [_total, _failed])
	DirAccess.remove_absolute(TEST_OPTIONS)
	quit(1 if _failed > 0 else 0)


func _wait_new(old: Node) -> Node:
	for i in 60:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			break
	await process_frame
	return current_scene


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
