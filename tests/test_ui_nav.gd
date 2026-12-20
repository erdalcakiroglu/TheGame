extends SceneTree
## Üs ekranlarının ortak yan menüsü (KURALLAR §143): her alt ekran menüyü gösterir, seçili girdi ekrana uyar,
## sekme girdileri sahneyi yeniden kurmaz, diğer girdiler hedef ekrana götürür. Kayıt değişmez.
##   godot --headless --path . --script tests/test_ui_nav.gd

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_nav_save.json"
	OptionsService.path = "user://test_nav_options.json"
	load("res://scripts/core/mission_save_service.gd").path = "user://test_nav_sortie.json"
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	SaveService.load_or_create(catalog)

	SceneFlow.go_to_hangar(self, catalog)
	var screen: Node = await _next(null)
	_selected(screen, "hangar", "Hangar")
	screen = await _press(screen, "missions")
	_selected(screen, "missions", "Görev Merkezi")
	screen = await _press(screen, "market")
	_selected(screen, "market", "Tedarik")
	var same := screen
	screen.shell.get_nav_button("maintenance").pressed.emit()
	await process_frame
	_check("Bakım aynı ekranın sekmesi", current_scene == same and screen.tab_id == "maintenance", screen.tab_id)
	_selected(screen, "maintenance", "Bakım sekmesi")
	screen.set_tab("munitions")
	_selected(screen, "market", "Mühimmat sekmesi Tedarik altında")
	screen = await _press(screen, "history")
	_selected(screen, "history", "Geçmiş")
	_check("geçmiş yokken İstatistik gizli", not screen.shell.get_nav_button("stats").visible, null)
	screen = await _press(screen, "settings")
	await process_frame
	await process_frame
	_check("Ayarlar Komuta Merkezi'nde açılır", screen.get("settings_panel") != null and screen.settings_panel.visible, screen.name)
	_selected(screen, "settings", "Ayarlar")

	DirAccess.remove_absolute(SaveService.path)
	DirAccess.remove_absolute(OptionsService.path)
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _press(screen: Node, id: String) -> Node:
	screen.shell.get_nav_button(id).pressed.emit()
	return await _next(screen)


func _next(old: Node) -> Node:
	for i in 600:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			await process_frame
			return current_scene
	return current_scene


func _selected(screen: Node, id: String, label: String) -> void:
	var button: Button = screen.shell.get_nav_button(id)
	_check(label + ": menü görünür ve girdi seçili", screen.shell.nav_rail.visible and button != null and button.button_pressed, screen.name)


func _check(label: String, ok: bool, info: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", label)
	else:
		_failed += 1
		printerr("FAIL  ", label, "  ", info)
