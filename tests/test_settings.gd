extends SceneTree
## UI-10 testleri (UI/UX v2.0 §25, UX-14 / UX-15 / UX-18): merkezi Ayarlar (sekmeler, HUD ayarlarının kalıcılığı,
## kontroller), Hareketi azalt (önizleme, menü kamerası, bildirim, ekran geçişi) ve ekran geçişinin girdiyi
## engellememesi. Gerçek kayda ve ayarlara dokunmaz.
##   godot --headless --path . --script tests/test_settings.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SettingsPanel := preload("res://scripts/ui/screens/settings_panel.gd")
const ScreenFade := preload("res://scripts/ui/kit/screen_fade.gd")
const Toast := preload("res://scripts/ui/kit/components/toast.gd")
const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

const SAVE := "user://test_settings_save.json"
const OPTIONS := "user://test_settings_options.json"

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	await process_frame
	root.size = Vector2i(1280, 720)
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale(_catalog.language)
	SaveService.save(FleetState.new_game(_catalog))
	await _tabs()
	await _hud_settings()
	await _controls()
	await _reduced_motion()
	await _transitions()
	await _layout()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## Ayarlar katmanı kendi başına (Komuta Merkezi ve ana menü aynı bileşeni kullanır).
func _panel() -> Control:
	var host := Control.new()
	host.theme = UiThemeV2.get_theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var panel: Control = SettingsPanel.new()
	host.add_child(panel)
	panel.build()
	return panel


func _free(panel: Control) -> void:
	panel.get_parent().queue_free()
	await process_frame


func _tabs() -> void:
	var panel := _panel()
	_check("beş sekme: ses, görüntü, HUD, kontroller, erişilebilirlik", panel.tab_buttons.keys() == SettingsPanel.TABS, panel.tab_buttons.keys())
	_check("başta Ses sekmesi, ses ayarı orada", panel.pages["audio"].visible and not panel.pages["hud"].visible
		and panel.volume_control.is_visible_in_tree() == false, null)   # katman kapalıyken görünmez
	panel.open()
	await process_frame
	_check("açılınca ses ayarı görünür, odak sekmede", panel.volume_control.is_visible_in_tree()
		and panel.tab_buttons["audio"].has_focus(), null)
	panel.tab_buttons["display"].pressed.emit()
	_check("Görüntü: kalite", panel.pages["display"].visible and not panel.pages["audio"].visible
		and panel.quality_control.is_visible_in_tree(), null)
	panel._unhandled_input(_escape())
	_check("Esc katmanı kapatır", not panel.visible, null)
	panel.open()
	_check("yeniden açılınca son sekme", panel.pages["display"].visible and panel.tab_id == "display", panel.tab_id)
	await _free(panel)


## UX-14: HUD ayarları görevin okuduğu seçeneklere yazılır ve yeniden açılışta (yeniden başlatma gibi) korunur.
func _hud_settings() -> void:
	var panel := _panel()
	_check("varsayılan HUD seçimleri işaretli", panel.hud_buttons["mode"][HudStyle.DEFAULT_MODE_ID].button_pressed
		and panel.hud_buttons["color"][HudStyle.DEFAULT_COLOR_ID].button_pressed
		and panel.hud_buttons["scale"][HudStyle.DEFAULT_SCALE].button_pressed
		and panel.hud_buttons["minimap"][HudStyle.DEFAULT_MINIMAP_ID].button_pressed
		and panel.hud_buttons["sensor"][HudStyle.DEFAULT_SENSOR_ID].button_pressed and HudStyle.DEFAULT_SENSOR_ID == "auto", null)
	panel.hud_buttons["sensor"]["thermal"].pressed.emit()
	panel.hud_buttons["mode"]["minimal"].pressed.emit()
	panel.hud_buttons["color"]["amber"].pressed.emit()
	panel.hud_buttons["scale"][125].pressed.emit()
	panel.hud_buttons["minimap"]["off"].pressed.emit()
	_check("seçimler hemen saklanır", OptionsService.load_hud_mode(HudStyle.MODES, "") == "minimal"
		and OptionsService.load_hud_color(HudStyle.COLOR_IDS, "") == "amber"
		and OptionsService.load_hud_scale(HudStyle.SCALES, 0) == 125
		and OptionsService.load_hud_minimap(HudStyle.MINIMAP_IDS, "") == "off"
		and OptionsService.load_hud_sensor(HudStyle.SENSOR_IDS, "") == "thermal", null)
	_check("diğer ayarlar korunur", not OptionsService.load_reduced_motion(), null)
	_check("yardımcı çizgiler varsayılan kapalı, opaklık %100", panel.hud_buttons["guides"]["off"].button_pressed
		and panel.hud_buttons["guides_alpha"][100].button_pressed, null)
	panel.hud_buttons["guides"]["on"].pressed.emit()
	panel.hud_buttons["guides_alpha"][70].pressed.emit()
	_check("yardımcı çizgi seçimi saklanır", OptionsService.load_hud_guides(false)
		and OptionsService.load_hud_guides_alpha(HudStyle.GUIDE_ALPHAS, 0) == 70, null)
	panel.hud_reset_button.pressed.emit()
	_check("varsayılana dön: HUD ayarları ilk değerlerinde", OptionsService.load_hud_color(HudStyle.COLOR_IDS, "") == HudStyle.DEFAULT_COLOR_ID
		and OptionsService.load_hud_mode(HudStyle.MODES, "") == HudStyle.DEFAULT_MODE_ID and not OptionsService.load_hud_guides(true)
		and OptionsService.load_hud_guides_alpha(HudStyle.GUIDE_ALPHAS, 0) == 100
		and panel.hud_buttons["color"][HudStyle.DEFAULT_COLOR_ID].button_pressed, null)
	panel.hud_buttons["sensor"]["thermal"].pressed.emit()
	panel.hud_buttons["mode"]["minimal"].pressed.emit()
	panel.hud_buttons["color"]["amber"].pressed.emit()
	panel.hud_buttons["scale"][125].pressed.emit()
	panel.hud_buttons["minimap"]["off"].pressed.emit()
	await _free(panel)
	panel = _panel()
	_check("yeniden açılışta seçimler korunur", panel.hud_buttons["mode"]["minimal"].button_pressed
		and panel.hud_buttons["color"]["amber"].button_pressed and panel.hud_buttons["scale"][125].button_pressed
		and panel.hud_buttons["minimap"]["off"].button_pressed and not panel.hud_buttons["mode"]["standard"].button_pressed
		and panel.hud_buttons["sensor"]["thermal"].button_pressed, null)
	_check("renk düğmesi kendi renginde", panel.hud_buttons["color"]["ice"].get_theme_color("font_color") == HudStyle.COLORS["ice"], null)
	await _free(panel)
	OptionsService.save_hud_mode(HudStyle.DEFAULT_MODE_ID)
	OptionsService.save_hud_color(HudStyle.DEFAULT_COLOR_ID)
	OptionsService.save_hud_scale(HudStyle.DEFAULT_SCALE)
	OptionsService.save_hud_minimap(HudStyle.DEFAULT_MINIMAP_ID)
	OptionsService.save_hud_sensor(HudStyle.DEFAULT_SENSOR_ID)


## UX-15: kontroller listesi yeni arayüz tuşlarını içerir; ana menüdeki Kontroller katmanı aynı metni gösterir.
func _controls() -> void:
	var text := SettingsPanel.controls_text()
	_check("kontroller: Esc, Tab, B, N ve H dahil, başlık satırı yok", text.contains("Tab") and text.contains("Esc")
		and text.contains("N") and not text.begins_with("KONTROLLER"), text.left(40))
	var panel := _panel()
	panel.set_tab("controls")
	_check("Kontroller sekmesi listeyi gösterir", _has_text(panel.pages["controls"], text), null)
	await _free(panel)
	var old := current_scene
	SceneFlow.go_to_menu(self)
	var menu: Node = await _wait_new(old)
	_check("ana menü Kontroller aynı metin", menu.controls_panel.body.get_child(0).text == text, null)


## UX-18: Hareketi azalt — önizleme dönmez, menü kamerası salınmaz, bildirim ve ekran geçişi solmaz.
func _reduced_motion() -> void:
	var panel := _panel()
	var emitted := []
	panel.motion_changed.connect(func(value: bool): emitted.append(value))
	_check("varsayılan: tam hareket", panel.motion_buttons["full"].button_pressed and not OptionsService.load_reduced_motion(), null)
	panel.motion_buttons["reduced"].pressed.emit()
	_check("Azaltılmış seçilince saklanır ve bildirilir", OptionsService.load_reduced_motion() and emitted == [true], emitted)
	await _free(panel)
	var toast: PanelContainer = Toast.new()
	root.add_child(toast)
	toast.show_message("deneme")
	_check("bildirim solmadan hemen görünür", toast.visible and is_equal_approx(toast.modulate.a, 1.0), toast.modulate.a)
	toast.hide_message()
	_check("bildirim solmadan hemen kapanır", not toast.visible, null)
	toast.queue_free()
	var old := current_scene
	SceneFlow.go_to_hangar(self, _catalog)
	var hangar: Node = await _wait_new(old)
	var stage: Node3D = hangar.stage
	_check("hangar önizlemesi kendiliğinden dönmez", stage != null and not stage.spinning, null)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	hangar._on_preview_input(release)
	_check("sürükleme bırakılınca da dönmez", not stage.spinning, null)
	_check("hareketi azaltınca ekran geçişi yok", not SceneFlow.uses_transitions() and not _fade_playing(), null)
	old = current_scene
	SceneFlow.go_to_menu(self)
	var menu: Node = await _wait_new(old)
	if menu.backdrop != null:
		_check("ana menü kamerası salınmaz", not menu.backdrop.moving, null)
		menu.settings_panel.motion_buttons["full"].pressed.emit()
		_check("Tam seçilince kamera hemen salınır", menu.backdrop.moving and not OptionsService.load_reduced_motion(), null)
	else:
		menu.settings_panel.motion_buttons["full"].pressed.emit()
		_check("ana menü (3D yok) ayarı değiştirir", not OptionsService.load_reduced_motion(), null)
	old = current_scene
	SceneFlow.go_to_hangar(self, _catalog)
	hangar = await _wait_new(old)
	_check("tam harekette önizleme döner", hangar.stage.spinning, null)


## Ekran geçişi: kısa sürer, girdiyi engellemez, sahne hemen değişir.
func _transitions() -> void:
	OptionsService.save_reduced_motion(false)
	var old := current_scene
	SceneFlow.go_to_records(self, _catalog)
	await process_frame
	await process_frame
	var fade: CanvasLayer = root.get_node_or_null(ScreenFade.NODE_NAME)
	_check("geçiş oynar, sahne hemen değişir", fade != null and fade.is_playing() and current_scene != old
		and current_scene.scene_file_path == SceneFlow.RECORDS_PATH, current_scene)
	_check("geçiş girdiyi engellemez", fade.shade.mouse_filter == Control.MOUSE_FILTER_IGNORE and fade.layer > 100, null)
	_check("geçiş başlangıçta koyu, sonra açılır", fade.shade.modulate.a < 1.0, fade.shade.modulate.a)
	await create_timer(UiTokens.PANEL_SECONDS + 0.15).timeout
	_check("geçiş 150–250 ms içinde biter", not fade.is_playing(), fade.shade.modulate.a)
	old = current_scene
	SceneFlow.go_to_base(self, _catalog)
	SceneFlow.go_to_base(self, _catalog)   # üst üste iki geçiş tek katman kullanır
	await _wait_new(old)
	var layers := root.get_children().filter(func(n): return n.name.begins_with(ScreenFade.NODE_NAME))
	_check("tek geçiş katmanı", layers.size() == 1, layers.size())
	await create_timer(UiTokens.PANEL_SECONDS + 0.15).timeout


func _fade_playing() -> bool:
	var fade: CanvasLayer = root.get_node_or_null(ScreenFade.NODE_NAME)
	return fade != null and fade.is_playing()


## 720p'de bütün sekmeler panelde kalır (taşma yok), Geri düğmesi ekranda.
func _layout() -> void:
	var panel := _panel()
	panel.open()
	for id in SettingsPanel.TABS:
		panel.set_tab(id)
		for i in 2:
			await process_frame
		var area: Rect2 = panel.get_viewport().get_visible_rect()
		var box: Rect2 = panel._panel.get_global_rect()
		_check("720p %s: panel ekranda, Geri görünür" % id, area.encloses(box) and area.encloses(panel.back_button.get_global_rect()),
			[box, area])
		var page: Control = panel.pages[id]
		var overflow := false
		for child in page.get_children():
			if (child as Control).get_global_rect().end.y > page.get_global_rect().end.y + 1.0:
				overflow = true
		_check("720p %s: içerik sayfadan taşmaz" % id, not overflow, null)
	await _free(panel)


func _wait_new(old: Node) -> Node:
	for i in 60:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			break
	await process_frame
	return current_scene


func _has_text(node: Node, text: String) -> bool:
	if node is Label and node.text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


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
