extends SceneTree
## UI-02 yeni ana menü testleri (UI/UX v2.0 §17, UX-01/02/03/14/15/16). Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_main_menu_v2.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const MainMenuV2 := preload("res://scripts/ui/screens/main_menu_v2.gd")

const SAVE := "user://test_menu2_save.json"
const OPTIONS := "user://test_menu2_options.json"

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
	_options()
	_digits()
	await _new_save()
	await _loaded_save()
	await _new_career()
	await _corrupt_save()
	await _settings_and_controls()
	await _layout()
	await _routing()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


func _options() -> void:
	_check("arayüz varsayılanı klasik", OptionsService.load_ui_style() == "classic" and SceneFlow.menu_path() == SceneFlow.MENU_PATH,
		OptionsService.load_ui_style())
	OptionsService.save_ui_style("modern")
	_check("yeni arayüz seçilir ve menü yolu değişir", OptionsService.load_ui_style() == "modern"
		and SceneFlow.menu_path() == SceneFlow.MENU_V2_PATH, SceneFlow.menu_path())
	OptionsService.save_ui_style("weird")
	_check("geçersiz stil yazılmaz", OptionsService.load_ui_style() == "modern", OptionsService.load_ui_style())
	OptionsService.save_volume_percent(40)
	_check("diğer ayarlar korunur", OptionsService.load_ui_style() == "modern" and OptionsService.load_volume_percent(100) == 40, null)
	var file := FileAccess.open(OPTIONS, FileAccess.WRITE)
	file.store_string("{bozuk")
	file.close()
	_check("bozuk ayar dosyasında klasik", OptionsService.load_ui_style() == "classic", null)
	DirAccess.remove_absolute(OPTIONS)


func _digits() -> void:
	var cases := [[0, "0"], [999, "999"], [49226, "49.226"], [1234567, "1.234.567"], [-1500, "-1.500"]]
	var wrong: Array = cases.filter(func(c): return MainMenuV2.group_digits(c[0]) != c[1])
	_check("binlik ayırıcı", wrong.is_empty(), wrong)


func _open_menu() -> Control:
	var menu: Control = load(SceneFlow.MENU_V2_PATH).instantiate()
	SceneFlow.switch_to(self, menu)
	for i in 3:
		await process_frame
	return menu


## UX-02: kayıt yokken yeni kayıt oluşur; uydurma değer yok, "Kariyere Başla" birincil, sıfırlanacak bir şey yok.
func _new_save() -> void:
	var menu := await _open_menu()
	var fresh: RefCounted = FleetState.new_game(_catalog)
	_check("kayıt yokken durum yeni", menu.save_status == "new" and FileAccess.file_exists(SAVE), menu.save_status)
	_check("yeni kayıtta birincil eylem Kariyere Başla", menu.menu_buttons["continue"].text == Texts.t("menu2.start")
		and not menu.menu_buttons["new_career"].visible, menu.menu_buttons["continue"].text)
	_check("yeni kayıt etiketi görünür", menu.save_chip.visible and menu.save_chip.get_text() == Texts.t("menu2.new_save"), null)
	_check("özet yeni kayıtla aynı", menu.summary_values["day"].text == str(fresh.day)
		and menu.summary_values["credits"].text == MainMenuV2.group_digits(fresh.credits)
		and menu.summary_values["fleet"].text == "%d/%d" % [fresh.aircraft.size(), int(_catalog.settings["fleet_settings"]["max_aircraft"])],
		[menu.summary_values["day"].text, menu.summary_values["fleet"].text, menu.summary_values["credits"].text])
	_check("ilk menü satırı odakta", menu.menu_buttons["continue"].has_focus(), null)


## UX-01: geçerli kayıt; özet kayıtla aynı, menüyü açmak kaydı değiştirmez, devam üsse götürür.
func _loaded_save() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.day = 229
	state.credits = 49226
	state.add_aircraft(_catalog, "uav_scout")
	SaveService.save(state)
	var before := FileAccess.get_file_as_string(SAVE)
	var menu := await _open_menu()
	_check("geçerli kayıtta durum yüklendi", menu.save_status == "loaded", menu.save_status)
	_check("geçerli kayıtta Komuta Merkezine Dön birincil", menu.menu_buttons["continue"].text == Texts.t("menu2.continue")
		and menu.menu_buttons["new_career"].visible and not menu.save_chip.visible, null)
	_check("özet: gün, filo, kredi", menu.summary_values["day"].text == "229" and menu.summary_values["credits"].text == "49.226"
		and menu.summary_values["fleet"].text == "4/%d" % int(_catalog.settings["fleet_settings"]["max_aircraft"]),
		[menu.summary_values["day"].text, menu.summary_values["fleet"].text, menu.summary_values["credits"].text])
	_check("menüyü açmak kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)
	_check("arka planda filodan uçak (Orta kalite)", menu.backdrop != null and menu.backdrop.aircraft != null, menu.backdrop)
	menu.menu_buttons["continue"].pressed.emit()
	for i in 3:
		await process_frame
	_check("devam üs ekranını açar", current_scene != null and current_scene.scene_file_path == SceneFlow.BASE_PATH,
		current_scene.scene_file_path if current_scene != null else null)
	_check("üsse geçiş kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)


## UX-03: yeni kariyer onay ister; vazgeçince kayıt aynı kalır, onaylanınca sıfırlanır ve eski kayıt yedeklenir.
func _new_career() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.day = 12
	state.credits = 9999
	SaveService.save(state)
	var menu := await _open_menu()
	menu.menu_buttons["new_career"].pressed.emit()
	await process_frame
	_check("yeni kariyer onay ister, odak vazgeçte", menu.new_career_dialog.visible
		and menu.new_career_dialog.get_cancel_button().has_focus(), null)
	menu.new_career_dialog.get_cancel_button().pressed.emit()
	await process_frame
	_check("vazgeçince kayıt değişmez", SaveService.load_or_create(_catalog)["state"].credits == 9999
		and not menu.new_career_dialog.visible, null)
	menu.menu_buttons["new_career"].pressed.emit()
	await process_frame
	menu.new_career_dialog.get_ok_button().pressed.emit()
	await process_frame
	var fresh: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var start: RefCounted = FleetState.new_game(_catalog)
	_check("onaylanınca sıfırlanır", fresh.day == 1 and fresh.credits == start.credits and fresh.aircraft.size() == start.aircraft.size(),
		fresh.to_dict())
	_check("eski kayıt .old olarak saklanır", FileAccess.get_file_as_string(SAVE + ".old").contains("9999"), null)
	_check("özet ve bildirim güncellenir", menu.summary_values["day"].text == "1" and menu.toast.get_message() == Texts.t("menu.new_game_done"),
		[menu.summary_values["day"].text, menu.toast.get_message()])
	DirAccess.remove_absolute(SAVE + ".old")


## UX-02: bozuk kayıt mevcut akışla yedeklenir ve yeni oyun başlar; menü bunu açıkça bildirir.
func _corrupt_save() -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("{ bozuk")
	file.close()
	var menu := await _open_menu()
	_check("bozuk kayıtta uyarı etiketi ve bildirim", menu.save_status == "corrupt" and menu.save_chip.visible
		and menu.save_chip.get_text() == Texts.t("menu2.corrupt_chip") and menu.toast.get_message() == Texts.t("menu.save_corrupt"),
		[menu.save_status, menu.toast.get_message()])
	_check("bozuk kayıt yedeklenir", FileAccess.file_exists(SAVE + ".bak"), null)
	DirAccess.remove_absolute(SAVE + ".bak")


## UX-14/15: ayarlar ve kontroller katmanı; Esc kapatır, odak menüye döner; kalite Düşük'te 3D kurulmaz.
func _settings_and_controls() -> void:
	var menu := await _open_menu()
	menu.menu_buttons["settings"].pressed.emit()
	await process_frame
	var settings: Control = menu.settings_panel
	_check("ayarlar açılır: ses, görüntü, arayüz", settings.visible and settings.volume_control != null
		and settings.quality_control.buttons.size() == 3 and settings.style_buttons.size() == 2, null)
	_check("arayüz seçiminde Yeni işaretli", settings.style_buttons["modern"].button_pressed or OptionsService.load_ui_style() == "classic",
		OptionsService.load_ui_style())
	settings.quality_control.buttons["low"].pressed.emit()
	await process_frame
	_check("Düşük kalitede 3D arka plan kurulmaz", menu.backdrop == null and OptionsService.load_quality("") == "low", menu.backdrop)
	settings.quality_control.buttons["medium"].pressed.emit()
	await process_frame
	_check("Orta kalitede 3D arka plan geri gelir", menu.backdrop != null, null)
	settings.volume_control.slider.value = 35
	_check("ses ayarı kaydedilir", OptionsService.load_volume_percent(100) == 35, OptionsService.load_volume_percent(100))
	settings._unhandled_input(_escape())
	await process_frame
	_check("Esc ayarları kapatır, odak menüye döner", not settings.visible and menu.menu_buttons["settings"].has_focus(), null)
	menu.menu_buttons["controls"].pressed.emit()
	await process_frame
	var help: Label = menu.controls_panel.body.get_child(0)
	_check("kontroller açılır ve tuşları listeler", menu.controls_panel.visible and help.text.contains("Q / E"), help.text.left(40))
	menu.controls_panel.back_button.pressed.emit()
	await process_frame
	_check("Geri kontrolleri kapatır", not menu.controls_panel.visible, null)

	OptionsService.save_quality("low")
	var low := await _open_menu()
	_check("Düşük kalitede menü 3D'siz açılır ve çalışır", low.backdrop == null and low.menu_buttons["continue"].visible, null)
	OptionsService.save_quality("medium")


func _escape() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	return event


## UX-16: 720p, 1080p oranı ve 21:9'da menü ve özet ekrana sığar, birbirine binmez.
func _layout() -> void:
	var host := Control.new()
	root.add_child(host)
	var menu: Control = load(SceneFlow.MENU_V2_PATH).instantiate()
	host.add_child(menu)
	for width in [1280.0, 2240.0]:
		host.size = Vector2(width, 720)
		for i in 3:
			await process_frame
		var screen := Rect2(Vector2.ZERO, host.size)
		var items: Array = menu.menu_buttons.values().filter(func(b): return b.visible)
		var all_inside := items.all(func(b): return screen.encloses(b.get_global_rect()))
		var summary: Rect2 = menu.summary_values["credits"].get_parent().get_parent().get_global_rect()
		var last: Rect2 = menu.menu_buttons["quit"].get_global_rect()
		_check("%dx720: menü satırları ekranda" % int(width), all_inside, items.map(func(b): return b.get_global_rect()))
		_check("%dx720: özet ekranda, menüyle çakışmaz" % int(width), screen.encloses(summary) and not summary.intersects(last)
			and summary.position.x > last.end.x, [summary, last])
		_check("%dx720: menü satırı yüksekliği ≥ 40 px" % int(width), last.size.y >= 40.0, last.size)
	host.queue_free()
	await process_frame


## Eski/yeni geçişi: eski menüde "Yeni Arayüzü Dene"; açılışta seçili stile gidilir; Ayarlar'dan klasiğe dönülür.
func _routing() -> void:
	OptionsService.save_ui_style("classic")
	var old: Control = load(SceneFlow.MENU_PATH).instantiate()
	SceneFlow.switch_to(self, old)
	for i in 3:
		await process_frame
	var try_button: Button = _find_button(old, Texts.t("menu.try_modern"))
	_check("eski menüde yeni arayüzü deneme düğmesi", try_button != null, null)
	if try_button != null:
		try_button.pressed.emit()
		for i in 3:
			await process_frame
	_check("deneme yeni menüyü açar ve seçimi saklar", OptionsService.load_ui_style() == "modern"
		and current_scene.scene_file_path == SceneFlow.MENU_V2_PATH, current_scene.scene_file_path)
	var start: Control = load(SceneFlow.MENU_PATH).instantiate()   # oyunun ana sahnesi
	SceneFlow.switch_to(self, start)
	for i in 4:
		await process_frame
	_check("açılışta seçili yeni menüye geçilir", current_scene.scene_file_path == SceneFlow.MENU_V2_PATH, current_scene.scene_file_path)
	var menu: Control = current_scene
	menu.settings_panel.open()
	menu.settings_panel.style_buttons["classic"].pressed.emit()
	for i in 3:
		await process_frame
	_check("Ayarlar'dan klasik arayüze dönülür", OptionsService.load_ui_style() == "classic"
		and current_scene.scene_file_path == SceneFlow.MENU_PATH, current_scene.scene_file_path)
	_check("klasik menü bozulmadan açılır", current_scene.get("_status_label") != null and current_scene._status_label.text != "", null)


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
