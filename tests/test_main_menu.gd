extends SceneTree
## UI-02 ana menü testleri (UI/UX v2.0 §17, UX-01/02/03/14/15/16). Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_main_menu.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")

const SAVE := "user://test_menu2_save.json"
const OPTIONS := "user://test_menu2_options.json"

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
	Texts.load_locale(_catalog.language)
	_options()
	_digits()
	await _new_save()
	await _girit_flight()
	await _loaded_save()
	await _daily_credit()
	await _new_career()
	await _corrupt_save()
	await _settings_and_controls()
	await _layout()
	await _routing()
	await _map_picker()
	current_scene.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


func _options() -> void:
	OptionsService.save_volume_percent(40)
	_check("ayar yazılır ve okunur", OptionsService.load_volume_percent(100) == 40, null)
	var file := FileAccess.open(OPTIONS, FileAccess.WRITE)
	file.store_string("{bozuk")
	file.close()
	_check("bozuk ayar dosyasında varsayılan", OptionsService.load_volume_percent(100) == 100, null)
	DirAccess.remove_absolute(OPTIONS)


func _digits() -> void:
	var cases := [[0, "0"], [999, "999"], [49226, "49.226"], [1234567, "1.234.567"], [-1500, "-1.500"]]
	var wrong: Array = cases.filter(func(c): return UiFormat.group_digits(c[0]) != c[1])
	_check("binlik ayırıcı", wrong.is_empty(), wrong)


func _open_menu() -> Control:
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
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
		and menu.summary_values["credits"].text == UiFormat.group_digits(fresh.credits)
		and menu.summary_values["fleet"].text == "%d/%d" % [fresh.aircraft.size(), int(_catalog.settings["fleet_settings"]["max_aircraft"])],
		[menu.summary_values["day"].text, menu.summary_values["fleet"].text, menu.summary_values["credits"].text])
	_check("ilk menü satırı odakta", menu.menu_buttons["continue"].has_focus(), null)


## Günlük kredi (KURALLAR §72): o takvim gününde ilk açılışta verilir, kaydedilir, bildirilir; ikinci açılışta verilmez.
func _girit_flight() -> void:
	var before := FileAccess.get_file_as_string(SAVE)
	var opener: Control = current_scene
	opener.menu_buttons["explore"].pressed.emit()
	await process_frame
	if current_scene == opener and opener.map_picker.visible:   # birden çok harita kurulu: seçim penceresinden Girit
		opener.map_picker.cards["girit"].pressed.emit()
	for i in 60:
		await process_frame
		if current_scene != null and current_scene.name == "MapExplorer":
			break
	var island := current_scene
	_check("ana menüden Girit uçuşu", island != null and island.name == "MapExplorer" and island.flight != null, island)
	if island == null or island.name != "MapExplorer" or island.flight == null:
		return
	var flight: Node = island.flight
	island.set_process(false)
	var start: Vector2 = flight.plane.position
	var initial: float = flight.altitude
	var heading: float = flight.plane.rotation
	if OS.get_cmdline_user_args().has("flight-preview"):
		for frame in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://docs/girit/flight.jpg", 0.88)   # belge görüntüleri JPEG
	for step in 20:
		flight.step(0.05,1,1)
	_check("İHA havada döner ve yükselir", flight.plane.is_airborne() and start.distance_to(flight.plane.position) > 25
		and flight.plane.rotation != heading and flight.altitude > initial, flight.altitude)
	var hold: Vector2 = flight.plane.position
	var pause := InputEventKey.new()
	pause.pressed = true
	pause.keycode = KEY_SPACE
	island._unhandled_input(pause)
	flight.advance(0.1)
	_check("boşluk tuşu uçuşu ve motor saatini durdurur", flight.paused and flight.clock.multiplier == 0 and hold == flight.plane.position, hold)
	island._unhandled_input(pause)
	island._toggle_flight()
	flight.advance(0.1)
	_check("harita uçuşu durdurur", not flight.active and hold == flight.plane.position, hold)
	island._toggle_flight()
	island.select_view(2)
	var clear := true
	for step in 400:
		flight.step(0.05,0,-1)
		if flight.altitude < island.elevation(flight.plane.position)+11.99:
			clear = false
	_check("alçalışta dağ sırtını aşar", clear, flight.altitude)
	island._return_to_missions()
	for i in 5:
		await process_frame
	_check("serbest uçuş ana menüye döner ve kaydı korur", current_scene.get("menu_buttons") != null
		and before == FileAccess.get_file_as_string(SAVE), null)


func _daily_credit() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.credits = 1000
	state.last_daily_credit = ""
	SaveService.save(state)
	var daily := int(_catalog.settings["economy_settings"]["daily_credits"])
	var menu := await _open_menu()
	var saved: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("günlük kredi verilir ve kaydedilir", menu.daily_credit == daily and saved.credits == 1000 + daily
		and saved.last_daily_credit == Time.get_date_string_from_system(), [menu.daily_credit, saved.credits, saved.last_daily_credit])
	_check("özet ve bildirim günlük krediyi yazar", menu.summary_values["credits"].text == UiFormat.group_digits(1000 + daily)
		and menu.toast.get_message() == Texts.t("menu2.daily_credit", [daily]), [menu.summary_values["credits"].text, menu.toast.get_message()])
	menu = await _open_menu()
	_check("aynı gün ikinci açılışta verilmez", menu.daily_credit == 0 and menu.state.credits == 1000 + daily and menu.toast.get_message() == "",
		[menu.daily_credit, menu.state.credits])
	_check("yeni oyun o günü verilmiş sayar (başlangıç kredisi kapsar)", FleetState.new_game(_catalog).last_daily_credit == Time.get_date_string_from_system(), null)


## UX-01: geçerli kayıt; özet kayıtla aynı, menüyü açmak kaydı değiştirmez, devam üsse götürür.
func _loaded_save() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.day = 229
	state.credits = 49226
	state.add_aircraft(_catalog, "uav_anka")
	SaveService.save(state)
	var before := FileAccess.get_file_as_string(SAVE)
	var menu := await _open_menu()
	_check("geçerli kayıtta durum yüklendi", menu.save_status == "loaded", menu.save_status)
	_check("geçerli kayıtta Komuta Merkezine Dön birincil", menu.menu_buttons["continue"].text == Texts.t("menu2.continue")
		and menu.menu_buttons["new_career"].visible and not menu.save_chip.visible, null)
	_check("özet: gün, filo, kredi", menu.summary_values["day"].text == "229" and menu.summary_values["credits"].text == "49.226"
		and menu.summary_values["fleet"].text == "%d/%d" % [state.aircraft.size(), int(_catalog.settings["fleet_settings"]["max_aircraft"])],
		[menu.summary_values["day"].text, menu.summary_values["fleet"].text, menu.summary_values["credits"].text])
	_check("menüyü açmak kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)
	_check("arka planda filodan uçak (Orta kalite)", menu.backdrop != null and menu.backdrop.aircraft != null, menu.backdrop)
	menu.menu_buttons["continue"].pressed.emit()
	for i in 3:
		await process_frame
	_check("devam üs ekranını açar", current_scene != null and current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH,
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
	_check("ayarlar açılır: ses, görüntü", settings.visible and settings.volume_control != null
		and settings.quality_control.buttons.has_all(["low", "medium", "high", "ultra", "auto"]), null)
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
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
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


## Oyunun ana sahnesi bu menüdür; eski sürümden kalan "ui_style" ayarı (klasik arayüz kaldırıldı) yok sayılır.
func _routing() -> void:
	_check("ana sahne yeni menü", str(ProjectSettings.get_setting("application/run/main_scene")) == SceneFlow.MENU_PATH,
		ProjectSettings.get_setting("application/run/main_scene"))
	var file := FileAccess.open(OPTIONS, FileAccess.WRITE)
	file.store_string(JSON.stringify({"ui_style": "classic", "volume_percent": 60}))
	file.close()
	SceneFlow.go_to_menu(self)
	for i in 4:
		await process_frame
	_check("eski klasik arayüz ayarı yok sayılır, menü açılır", current_scene.scene_file_path == SceneFlow.MENU_PATH
		and current_scene.get("menu_buttons") != null and OptionsService.load_volume_percent(100) == 60, current_scene.scene_file_path)
	current_scene.menu_buttons["continue"].pressed.emit()
	for i in 3:
		await process_frame
	_check("eski ayarla da üs Komuta Merkezi", current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, current_scene.scene_file_path)


## Harita seçimi (KURALLAR §119): tek haritada satır doğrudan açar; iki haritada seçim penceresi açılır.
func _map_picker() -> void:
	var menu: Control = await _open_menu()
	_check("birden çok harita kuruluyken satır genel adla, pencere kapalı", menu.menu_buttons["explore"].text == "Serbest Uçuş" and not menu.map_picker.visible,
		menu.menu_buttons["explore"].text)
	var both := CatalogLoader.new()
	both.load_all(CatalogLoader.DEFAULT_PATHS, ["res://content", "res://tests/fixtures/content"])
	menu.catalog = both
	menu._on_item("explore")
	await process_frame
	var picker: Control = menu.map_picker
	_check("seçim penceresi kurulu bütün haritaları gösterir", picker.visible and picker.cards.keys() == ["girit", "malta", "meis"], picker.cards.keys())
	_check("Malta kartı 46 × 46 km", picker.cards.has("malta") and picker.cards["malta"].find_children("", "Label", true, false)[1].text == "46 × 46 km", null)
	if not picker.cards.has("meis"):
		return
	var card: Button = picker.cards["meis"]
	var texts := card.find_children("", "Label", true, false).map(func(label): return label.text)
	_check("kartta ad, gerçek boy ve önizleme", texts == ["Meis", "15 × 15 km"]
		and card.find_children("", "TextureRect", true, false)[0].texture != null, texts)
	_check("Girit kartı 307 × 123 km", picker.cards["girit"].find_children("", "Label", true, false)[1].text == "307 × 123 km", null)
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	picker._unhandled_input(cancel)
	_check("Esc pencereyi kapatır, menü kalır", not picker.visible and current_scene == menu, null)
	menu._on_item("explore")
	await process_frame
	picker.cards["meis"].pressed.emit()   # pencere her açılışta kartları yeniden kurar
	for i in 60:
		await process_frame
		if current_scene != null and current_scene.name == "MapExplorer":
			break
	_check("seçilen harita açılır", current_scene != null and current_scene.name == "MapExplorer" and current_scene.get("map_id") == "meis"
		and current_scene.regions == 4, current_scene)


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
