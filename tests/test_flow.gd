extends SceneTree
## Ekran akışı testi: menü → hazırlık → görev → (geri) menü. Çalıştırma:
##   godot --headless --path . --script tests/test_flow.gd

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")

var _failed := 0
var _total := 0


func _init() -> void:
	SaveService.path = "user://test_save.json"   # gerçek kayda dokunma
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	_check("menü açılır", current_scene.name == "MainMenu", current_scene.name)
	_check("menü yazıları dil dosyasından", Texts.t("menu.new_mission") == "Yeni Görev", Texts.t("menu.new_mission"))
	menu._on_new_mission_pressed()
	await process_frame
	await process_frame
	_check("yeni görev → hazırlık ekranı", current_scene.name == "PreparationScreen", current_scene.name)
	_check("eski sahne kaldırıldı", not is_instance_valid(menu) or menu.is_queued_for_deletion(), [])
	var prep: Control = current_scene
	_check("hazırlık, menünün kataloğunu kullanır", prep._catalog != null and prep._catalog == prep.catalog, [])
	prep._back_button.pressed.emit()
	await process_frame
	await process_frame
	_check("geri → menü", current_scene.name == "MainMenu", current_scene.name)
	current_scene._on_new_mission_pressed()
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
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
