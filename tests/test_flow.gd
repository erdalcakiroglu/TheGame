extends SceneTree
## Ekran akışı testi: menü → hazırlık → görev → (geri) menü. Çalıştırma:
##   godot --headless --path . --script tests/test_flow.gd

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

## Oyuncunun arayüz seçimi (yeni/klasik) testi etkilemesin diye ayrı ayar dosyası.
const TEST_OPTIONS := "user://test_flow_options.json"

var _failed := 0
var _total := 0


func _init() -> void:
	SaveService.path = "user://test_save.json"   # gerçek kayda dokunma
	if FileAccess.file_exists(SaveService.path):
		DirAccess.remove_absolute(SaveService.path)
	OptionsService.path = TEST_OPTIONS
	DirAccess.remove_absolute(TEST_OPTIONS)
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	_check("menü açılır", current_scene.name == "MainMenu", current_scene.name)
	_check("menü yazıları dil dosyasından", Texts.t("menu.go_base") == "Üsse Git", Texts.t("menu.go_base"))
	menu._on_base_pressed()
	await process_frame
	await process_frame
	_check("üsse git → üs ekranı", current_scene.name == "BaseScreen", current_scene.name)
	current_scene._select_buttons["ac_2"].pressed.emit()
	await process_frame
	await process_frame
	_check("uçak seç → hazırlık ekranı", current_scene.name == "PreparationScreen", current_scene.name)
	_check("eski sahne kaldırıldı", not is_instance_valid(menu) or menu.is_queued_for_deletion(), [])
	var prep: Control = current_scene
	_check("hazırlık, menünün kataloğunu kullanır", prep._catalog != null and prep._catalog == prep.catalog, [])
	prep._back_button.pressed.emit()
	await process_frame
	await process_frame
	_check("geri → üs", current_scene.name == "BaseScreen", current_scene.name)
	current_scene._select_buttons["ac_2"].pressed.emit()
	await process_frame
	await process_frame
	prep = current_scene
	_check("start kapalı (boş yükleme)", prep._start_button.disabled, [])
	prep._change_count("standard", 1)
	prep._on_start_pressed()
	await process_frame
	await process_frame
	await process_frame
	_check("hazırlık → görev sahnesi", current_scene.name == "MissionScene", current_scene.name)
	_check("görev: seçilen yükleme uygulandı", current_scene._aircraft.get_ammo("standard") == 1, [])
	_check("görev: seçilen uçak", current_scene._aircraft.display_name == "İHA-02" and current_scene.aircraft_uid == "ac_2", current_scene._aircraft.display_name)
	current_scene._controller.abandon()
	for i in 3:
		await process_frame
	_check("sonuç ekranı uçak kimliğini taşır", current_scene.name == "ResultsScreen" and current_scene.result["aircraft_uid"] == "ac_2", current_scene.name)
	print("\n%d test, %d başarısız" % [_total, _failed])
	DirAccess.remove_absolute(TEST_OPTIONS)
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
