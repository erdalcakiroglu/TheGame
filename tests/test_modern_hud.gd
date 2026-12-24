extends SceneTree
## UI-07 (HUD-02–04): yeni görev HUD'u. Yeni arayüz seçiliyken görev sahnesi ModernHud kurar; değerler eski
## gösterge paneliyle aynıdır; mühimmat, zaman hızı, Esc menüsü (duraklatma ve geri dönüş), görevi bırakma,
## 359→000 yön sarması ve 720p/1080p yerleşim (çakışma yok, ekrandan taşma yok).
## HUD-05: Tab ile modlar, B ile sinematik mod, renk teması ve ölçek; ayarların yeniden açılışta korunması;
## arazi uyarısı; bütün mod ve ölçeklerde 720p/1080p yerleşim.
## HUD-06: mini harita (her kamera görünümünde, N ile aç/kapat, boy ayarı, kalıcı) ve dünya etiketlerinin
## sadeleştirilmesi (üst üste binen yazılardan önemli olan kalır, sinematikte hepsi gizli).
## HUD-07: 720p, 1080p, 1440p, ultrawide ve 4K'da bütün mod ve ölçeklerde yerleşim; eksik ve sıfır değer;
## uyarıların her normal modda görünmesi; Standart moddaki HUD alanı; hangar düğmesi.

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const ModernHud := preload("res://scripts/ui/hud/modern_hud.gd")
const HeadingTape := preload("res://scripts/ui/hud/heading_tape.gd")
const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")
const WorldLabels := preload("res://scripts/ui/hud/world_labels.gd")

const TEST_SAVE := "user://test_modern_hud_save.json"
const TEST_OPTIONS := "user://test_modern_hud_options.json"

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = TEST_SAVE
	OptionsService.path = TEST_OPTIONS
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_OPTIONS)
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	load("res://tests/fixed_balance.gd").pin_scenarios(catalog)
	Texts.load_locale(catalog.language)
	SaveService.load_or_create(catalog)

	# Yön şeridi tek başına: 359 → 000 sarması
	var tape: Control = HeadingTape.new()
	root.add_child(tape)
	tape.set_heading(359.6)
	var wrapped: String = tape.get_text()
	tape.set_heading(-1.0)
	_check("yön 359.6 → 000°, -1 → 359°", wrapped == "000°" and tape.get_text() == "359°", [wrapped, tape.get_text()])
	tape.queue_free()

	# Etiket seçimi: öncelikli olan kalır, çakışan gizlenir, boş kutu (kamera arkası) gizlenir
	var picked: Array = WorldLabels.pick([
		{"rect": Rect2(0, 0, 100, 20), "priority": 1.2},
		{"rect": Rect2(50, 10, 100, 20), "priority": 0.0},
		{"rect": Rect2(300, 0, 100, 20), "priority": 2.0},
		{"rect": Rect2(), "priority": 1.0},
	])
	_check("etiket seçimi: saldırılan hedef kalır, çakışan gizlenir", picked == [false, true, true, false], picked)

	root.size = Vector2i(1280, 720)   # headless pencerenin varsayılan boyu küçük; HUD ölçeği pencereye bakar
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "sample_basic", "ac_1", "normal")
	var scene: Node = await _wait_scene("MissionScene")
	_check("görev sahnesi açılır", scene != null, [])
	if scene == null:
		_finish()
		return
	var hud: CanvasLayer = scene._hud
	_check("yeni arayüzde ModernHud kurulur", hud.get_script() == ModernHud, hud.get_script())
	_check("eski gösterge paneli gizli veri kaynağıdır", hud.instrument_panel != null and not hud.instrument_panel.visible, [])
	_check("içeriden görünümün eski uçuş göstergesi açılmaz", not hud.shows_flight_hud(), [])
	_check("ayar yokken Standart mod, beyaz, %100", hud.mode == "standard" and hud.color_id == "white" and hud.hud_scale == 100
		and HudStyle.primary == HudStyle.COLORS["white"] and HudStyle.PRIMARY == HudStyle.COLORS[HudStyle.DEFAULT_COLOR_ID]
		and hud.heading_tape.visible and not hud.details_box.visible, [hud.mode, hud.color_id])
	scene.set_process(false)
	var aircraft: Node2D = scene._aircraft
	var panel: PanelContainer = hud.instrument_panel

	# Değerler eski panelle aynı
	aircraft.command_move(aircraft.position + Vector2.UP.rotated(aircraft._runway_angle) * 700.0)
	_run(scene, 25.0)
	panel.refresh()
	hud._process(0.0)
	_check("hız şeridi panel hızını gösterir", hud.speed_tape.value_text == str(int(round(panel.speed_kmh))) and panel.speed_kmh > 0.0,
		[hud.speed_tape.value_text, panel.speed_kmh])
	_check("irtifa şeridi panel irtifasını gösterir", panel.get_value_text("altitude").begins_with(hud.altitude_tape.value_text)
		and panel.altitude > 0.0, [hud.altitude_tape.value_text, panel.get_value_text("altitude")])
	var tall: Control = hud.altitude_tape
	var shown_before: String = tall.value_text
	tall.value_text = "18.300"
	var room: float = tall.size.x - HudStyle.px(tall.SCALE_WIDTH) - HudStyle.px(10)
	var drawn: float = tall.get_theme_default_font().get_string_size("18.300", HORIZONTAL_ALIGNMENT_LEFT, -1, tall._value_size(room)).x
	_check("beş haneli irtifa şeride sığar", drawn <= room, [drawn, room])
	tall.value_text = shown_before
	_check("yön şeridi panel yönünü gösterir", hud.heading_tape.get_text() == "%03d°" % panel.heading_deg,
		[hud.heading_tape.get_text(), panel.heading_deg])
	_check("uçuş durumu paneldeki durumla aynı", hud.flight_state_label.text == HudStyle.upper(panel.get_value_text("state")),
		[hud.flight_state_label.text, panel.get_value_text("state")])
	_check("gövde ve enerji çubukları uçaktan", hud.hull_bar.current == aircraft.hp and is_equal_approx(hud.energy_bar.current, aircraft.energy),
		[hud.hull_bar.current, hud.energy_bar.current])
	var progress: Vector2i = scene._controller.get_objective_progress()
	_check("hedef sayacı", hud._objectives_label.text == Texts.t("hud2.objectives", [progress.x, progress.y]), hud._objectives_label.text)
	_check("süre etiketi", hud._time_label.text.ends_with(" / 15:00"), hud._time_label.text)

	# Uyarılar paneldeki duruma göre
	panel.lock_warning = true
	panel.lock_seconds = 3
	panel.energy_warning = true
	hud._refresh_warnings()
	_check("kilitlenme uyarısı süreyle görünür, tehdit onun altında gizli", hud._warning_chips["lock"].visible
		and hud._warning_chips["lock"].get_text() == Texts.t("hud2.warn_lock", [3]) and not hud._warning_chips["threat"].visible
		and hud._warning_chips["energy"].visible, [])
	panel.lock_warning = false
	panel.energy_warning = false
	hud._refresh_warnings()
	_check("durum bitince uyarılar kalkar", not hud._warning_chips["lock"].visible and not hud._warning_chips["energy"].visible, [])

	# Mühimmat düğmeleri
	var button: Button = hud._buttons["light"]
	var munition: Dictionary = catalog.get_munition("light")
	_check("mühimmat düğmesi kısa ad ve adet", button.text == Texts.t("hud2.munition", [munition["display_name"], 2])
		and button.tooltip_text != "", button.text)
	button.pressed.emit()
	_check("düğme mühimmatı seçer", aircraft.selected_munition_id == "light", aircraft.selected_munition_id)
	_check("mühimmat varken 'yok' yazısı gizli", not hud.empty_munitions_label.visible, [])
	aircraft.apply_loadout({})
	await process_frame
	_check("mühimmat yokken boş durum görünür", hud._buttons.is_empty() and hud.empty_munitions_label.visible, hud._buttons.size())

	# Zaman hızı düğmeleri aynı komut
	hud._speed_buttons[0.0].pressed.emit()
	_check("II düğmesi duraklatır", scene._clock.multiplier == 0.0, scene._clock.multiplier)
	hud._speed_buttons[1.0].pressed.emit()
	_check("1× düğmesi çalıştırır ve seçili görünür", scene._clock.multiplier == 1.0 and hud._speed_buttons[1.0].button_pressed, [])

	# Esc menüsü: açılır, oyunu durdurur, kapanınca eski hıza döner
	hud._speed_buttons[2.0].pressed.emit()
	hud._unhandled_input(_action(&"ui_cancel"))
	_check("Esc menüyü açar ve oyunu durdurur", hud.pause_menu.visible and scene._clock.multiplier == 0.0, scene._clock.multiplier)
	hud.pause_menu._unhandled_input(_action(&"ui_cancel"))
	_check("Esc ile kapanır, 2× hıza döner", not hud.pause_menu.visible and scene._clock.multiplier == 2.0, scene._clock.multiplier)
	var sections: Node = hud.pause_menu._settings
	_check("ses, görüntü ve HUD ayarları menüde (HUD en altta)", hud.volume_control != null and hud.pause_menu.is_ancestor_of(hud.volume_control)
		and sections.get_child_count() == 3 and sections.get_child(2).is_ancestor_of(hud.mode_buttons["standard"]), sections.get_child_count())
	# Açık hedef bilgisi önce kapanır; menü açılmaz
	hud.target_info.visible = true
	hud._unhandled_input(_action(&"ui_cancel"))
	_check("Esc önce açık paneli kapatır", not hud.pause_menu.visible, [])
	hud.target_info.visible = false
	# Kontroller
	hud.open_menu()
	hud.pause_menu.controls_requested.emit()
	_check("Kontroller yardımı açar ve menüyü kapatır", hud.controls_help.visible and not hud.pause_menu.visible
		and scene._clock.multiplier == 2.0, [])
	hud._unhandled_input(_action(&"ui_cancel"))
	_check("Esc yardımı kapatır", not hud.controls_help.visible and not hud.pause_menu.visible, [])
	# Görevi bırak: menüden onay penceresi; vazgeçince eski hız
	hud.open_menu()
	hud.pause_menu.abandon_chosen.emit()
	_check("Görevi Bırak onay ister, oyun durur", hud.abandon_dialog.visible and not hud.pause_menu.visible
		and scene._clock.multiplier == 0.0, scene._clock.multiplier)
	hud.abandon_dialog.canceled.emit()
	hud.abandon_dialog.hide()
	_check("vazgeçince 2× hıza döner", scene._clock.multiplier == 2.0, scene._clock.multiplier)

	# HUD-05: Tab ile modlar (kaydedilir)
	hud._unhandled_input(_action(&"hud_cycle_mode"))
	_check("Tab: Standart → Detaylı, üs mesafesi ve uçuş süresi görünür", hud.mode == "detailed" and hud.details_box.visible
		and OptionsService.load_hud_mode(HudStyle.MODES, "") == "detailed" and hud.get_message() == Texts.t("hud2.mode_changed", [Texts.t("hud2.mode_detailed")]), hud.mode)
	panel.refresh()
	hud._process(0.0)
	_check("Detaylı modda değerler panelden", hud._detail_values["base"].text == panel.get_value_text("base")
		and hud._detail_values["endurance"].text == panel.get_value_text("endurance"), hud._detail_values["base"].text)
	hud._unhandled_input(_action(&"hud_cycle_mode"))
	_check("Tab: Detaylı → Minimal: pusula yok, şeritler ve durum kompakt, mühimmat ve süre var", hud.mode == "minimal"
		and not hud.heading_tape.visible and hud.speed_tape.compact and hud.altitude_tape.compact and not hud.aircraft_name_label.visible
		and hud.equipment_box.visible and hud.timer_box.visible and hud.mission_box.visible, hud.mode)
	hud._unhandled_input(_action(&"hud_cycle_mode"))
	_check("Tab: Minimal → Standart", hud.mode == "standard" and hud.heading_tape.visible and not hud.speed_tape.compact
		and OptionsService.load_hud_mode(HudStyle.MODES, "") == "standard", hud.mode)
	# B: sinematik mod; Esc yine çalışır; B ile önceki moda döner; sinematik kaydedilmez
	hud._unhandled_input(_action(&"hud_toggle_visibility"))
	hud._process(0.0)
	var extras_hidden := true
	for child in hud.get_children():
		if child is CanvasItem and child.get_script() != null and str(child.get_script().resource_path).contains("radar_scope"):
			extras_hidden = extras_hidden and child.modulate.a == 0.0
	_check("B: sinematik modda HUD ve radar gizli, ipucu görünür", hud.mode == "cinematic" and not hud.root.visible and extras_hidden
		and hud.cinematic_hint.visible and OptionsService.load_hud_mode(HudStyle.MODES, "") == "standard", hud.mode)
	hud._unhandled_input(_action(&"ui_cancel"))
	_check("sinematikte Esc menüyü açar", hud.pause_menu.visible and scene._clock.multiplier == 0.0, [])
	hud._unhandled_input(_action(&"hud_toggle_visibility"))
	_check("menü açıkken B işlemez", hud.mode == "cinematic", hud.mode)
	hud.pause_menu.close()
	hud._unhandled_input(_action(&"hud_toggle_visibility"))
	hud._process(0.0)
	_check("B: önceki moda döner, radar geri gelir", hud.mode == "standard" and hud.root.visible and not hud.cinematic_hint.visible, hud.mode)
	# Menüdeki HUD ayarları: mod, renk, ölçek
	hud.mode_buttons["detailed"].pressed.emit()
	_check("menüden mod seçilir", hud.mode == "detailed" and hud.mode_buttons["detailed"].button_pressed, hud.mode)
	hud.color_buttons["amber"].pressed.emit()
	var amber: Color = HudStyle.COLORS["amber"]
	var mission_color: Color = hud._mission_label.get_theme_color("font_color")
	var speed_button: Button = hud._speed_buttons[1.0]
	_check("renk teması: yazı, şerit ve düğmeler kehribar olur, kaydedilir", HudStyle.primary == amber and mission_color == amber
		and hud.heading_tape.color == amber and hud.speed_tape.color == amber and speed_button.get_theme_color("font_pressed_color") == amber
		and hud._objectives_label.get_theme_color("font_color") == HudStyle.SECONDARY
		and OptionsService.load_hud_color(HudStyle.COLOR_IDS, "") == "amber", [mission_color, hud.heading_tape.color])
	hud.scale_buttons[150].pressed.emit()
	await process_frame
	var screen_size: Vector2 = hud.get_viewport().get_visible_rect().size
	_check("ölçek %150: kök büyür, ekranı tam kaplar, kaydedilir", hud.root.scale == Vector2(1.5, 1.5)
		and (hud.root.size * 1.5).is_equal_approx(screen_size) and OptionsService.load_hud_scale(HudStyle.SCALES, 0) == 150, [hud.root.size, screen_size])

	# Arazi uyarısı (3D yükseklik sistemi)
	panel.set_process(false)
	var altitude_system: RefCounted = panel.altitude_system
	altitude_system.terrain_warning = true
	hud._refresh_warnings()
	_check("arazi uyarısı metin ve ikonla görünür", hud._warning_chips["terrain"].visible
		and hud._warning_chips["terrain"].get_text() == Texts.t("hud2.warn_terrain") and hud._warning_chips["terrain"].has_icon(), [])

	# Mini harita: dış görünümde de görünür, N ile kapanır/açılır, Minimal ve sinematikte yok
	hud.set_mode("standard")
	hud._process(0.0)
	var radar: Control = hud._radar
	_check("mini harita dış (takip) görünümünde de sol altta görünür", radar != null and radar.visible
		and not scene.camera_rig.inside and hud.minimap == "normal", [radar != null, scene.camera_rig.inside])
	hud._unhandled_input(_action(&"hud_toggle_minimap"))
	hud._process(0.0)
	_check("N: mini harita kapanır, kaydedilir", not radar.visible and hud.minimap == "off"
		and OptionsService.load_hud_minimap(HudStyle.MINIMAP_IDS, "") == "off"
		and hud.get_message() == Texts.t("hud2.minimap_changed", [Texts.t("hud2.minimap_off")]), hud.minimap)
	hud._unhandled_input(_action(&"hud_toggle_minimap"))
	hud._process(0.0)
	_check("N: son boyuyla geri açılır", radar.visible and hud.minimap == "normal", hud.minimap)
	# Yardımcı çizgiler (KURALLAR §186): varsayılan kapalı; G açar ve saklar; opaklık; varsayılana dön.
	scene.set_process(true)
	for i in 3:
		await process_frame
	_check("yardımcı çizgiler varsayılan kapalı: menzil yayı ve sensör alanı çizilmez", not hud.guides and hud.guides_buttons["off"].button_pressed
		and not scene.scan_ring.visible and not scene.camera_cone.visible
		and scene.range_rings.values().all(func(ring): return not ring.visible), hud.guides)
	var guide_key := InputEventKey.new()
	guide_key.physical_keycode = KEY_G
	guide_key.pressed = true
	scene._unhandled_input(guide_key)
	for i in 3:
		await process_frame
	_check("G: çizgiler açılır, kaydedilir", hud.guides and OptionsService.load_hud_guides(false) and hud.guides_buttons["on"].button_pressed
		and scene.scan_ring.visible and hud.get_message() == Texts.t("hud2.guides_changed", [Texts.t("hud2.guides_on")]), hud.guides)
	hud.guides_alpha_buttons[40].pressed.emit()
	for i in 3:
		await process_frame
	_check("opaklık %40: çizgiler solar, kaydedilir", is_equal_approx(scene.scan_ring.transparency, 0.6)
		and OptionsService.load_hud_guides_alpha(HudStyle.GUIDE_ALPHAS, 0) == 40, scene.scan_ring.transparency)
	hud.color_buttons["ice"].pressed.emit()
	hud.reset_button.pressed.emit()
	for i in 3:
		await process_frame
	_check("varsayılana dön: beyaz, Standart, çizgiler kapalı, opaklık %100", hud.color_id == HudStyle.DEFAULT_COLOR_ID and hud.mode == "standard"
		and not hud.guides and hud.guides_alpha == 100 and not scene.scan_ring.visible
		and OptionsService.load_hud_color(HudStyle.COLOR_IDS, "") == "white" and not OptionsService.load_hud_guides(true), [hud.color_id, hud.guides])
	scene.set_process(false)
	# Sensör ekranı (KURALLAR §66): T sıradaki seçeneğe geçer, seçim saklanır; Esc menüsünde de seçilir.
	_check("sensör ekranı varsayılanı otomatik", hud.sensor_view == "auto" and hud.sensor_buttons["auto"].button_pressed, hud.sensor_view)
	hud._unhandled_input(_action(&"hud_cycle_sensor"))
	_check("T: sıradaki sensör ekranı (kamera), kaydedilir", hud.sensor_view == "camera"
		and OptionsService.load_hud_sensor(HudStyle.SENSOR_IDS, "") == "camera" and hud.sensor_buttons["camera"].button_pressed
		and hud.get_message() == Texts.t("hud2.sensor_changed", [Texts.t("hud2.sensor_camera")]), hud.sensor_view)
	hud._unhandled_input(_action(&"hud_cycle_sensor"))
	hud._unhandled_input(_action(&"hud_cycle_sensor"))
	_check("T: termalden sonra kapalı", hud.sensor_view == "off", hud.sensor_view)
	hud.sensor_buttons["auto"].pressed.emit()
	_check("menüden sensör ekranı otomatik", hud.sensor_view == "auto"
		and OptionsService.load_hud_sensor(HudStyle.SENSOR_IDS, "") == "auto", hud.sensor_view)
	hud.minimap_buttons["large"].pressed.emit()
	hud._process(0.0)
	_check("menüden büyük mini harita", hud.minimap == "large" and radar.radius > 92.0 and hud.minimap_buttons["large"].button_pressed,
		radar.radius)
	hud.set_mode("minimal")
	hud._process(0.0)
	_check("Minimal modda mini harita yok", not radar.visible, [])
	hud.set_mode("standard")

	# Dünya etiketleri: görünen yazılar birbirine binmez; sinematikte hepsi gizli. Bütün hedefler (yalnız
	# bu test için) keşfedilmiş sayılır ve kamera hepsini görecek kadar yukarı alınır.
	var discovered := {}
	for view in scene.target_views.values():
		discovered[view] = view.target.visible
		view.target.visible = true
	scene.camera_rig.set_chase(false)
	scene.camera_rig._apply()
	scene.refresh_view()
	var camera: Camera3D = scene.camera_rig.camera
	var label_rects: Array[Rect2] = []
	var labels_total := 0
	for view in scene.target_views.values():
		if view.visible:
			labels_total += 1
			if view.label.visible:
				label_rects.append(WorldLabels.screen_rect(camera, view.label))
	var label_overlap := false
	for a in label_rects.size():
		for b in range(a + 1, label_rects.size()):
			label_overlap = label_overlap or label_rects[a].intersects(label_rects[b])
	_check("görünen dünya etiketleri birbirine binmez", labels_total >= 2 and label_rects.size() >= 1 and not label_overlap
		and label_rects.size() + hud.hidden_labels == labels_total, [label_rects.size(), hud.hidden_labels, labels_total])
	# Başka hedefin yazısı saldırılan hedefin modelinin üstüne düşerse o karede gizlenir (KURALLAR §66).
	var shown_views: Array = scene.target_views.values().filter(func(v): return v.visible)
	# Saldırılan hedef kameranın önünde seçilir (arkadaki yazı zaten gizlenir); öteki yanına taşınır.
	var in_front: Array = shown_views.filter(func(v): return WorldLabels.screen_rect(camera, v.label).has_area())
	var focus_view: Node3D = in_front[0]
	var other_view: Node3D = shown_views[1] if shown_views[0] == focus_view else shown_views[0]
	var other_at: Vector3 = other_view.position
	other_view.position = focus_view.position + Vector3(0, -other_view.label.position.y, 0)   # yazısı hedefin ortasında
	WorldLabels.arrange(camera, scene.target_views.values(), focus_view.target, scene._aircraft.position, false)
	_check("başka hedefin yazısı saldırılan hedefin üstünde gizlenir", focus_view.label.visible and not other_view.label.visible,
		[focus_view.label.visible, other_view.label.visible])
	other_view.position = other_at
	scene.refresh_view()
	hud.toggle_cinematic()
	scene.refresh_view()
	var any_label := false
	for view in scene.target_views.values():
		any_label = any_label or (view.visible and view.label.visible)
	_check("sinematik modda dünya etiketleri gizli", not any_label and hud.hidden_labels == labels_total, hud.hidden_labels)
	hud.toggle_cinematic()
	for view in discovered:
		view.target.visible = discovered[view]
	scene.camera_rig.set_chase(true)

	# Eksik ve sıfır değer
	hud.speed_tape.set_value(NAN)
	_check("değer yoksa şeritte \"—\"", hud.speed_tape.value_text == "—", hud.speed_tape.value_text)
	hud.speed_tape.set_value(0.0)
	_check("sıfır değer \"0\"", hud.speed_tape.value_text == "0", hud.speed_tape.value_text)

	# Standart mod alanı (1080p, %100, mini harita normal): görünen kalıcı göstergelerin kutu birleşimi / ekran
	root.size = Vector2i(1920, 1080)
	hud.choose_scale(100)
	hud.choose_minimap("normal")
	hud.set_mode("standard")
	for i in 4:
		await process_frame
	var area := _hud_area(hud, true)
	var area_without_map := _hud_area(hud, false)
	print("      Standart HUD alanı: %%%.1f (mini harita hariç %%%.1f)" % [area * 100.0, area_without_map * 100.0])
	_check("Standart HUD alanı mini harita hariç ≤ %10 (mini harita kullanıcı kararıyla açık)", area_without_map <= 0.10 and area > area_without_map,
		[area, area_without_map])

	# Yerleşim: 720p, 1080p, 1440p, ultrawide ve 4K; bütün mod ve ölçeklerde göstergeler ekranda, birbirine binmez
	# (uyarılar, mesaj ve büyük mini harita açık). Uyarılar her normal modda görünür.
	panel.lock_warning = true
	panel.lock_seconds = 4
	panel.energy_warning = true
	hud.show_message("Uzun bir olay mesajı: hedef vuruldu, savunma ateş etti, uçak üsse dönüyor ve ikmal bekliyor.")
	hud.choose_minimap("large")
	var layout_failures := []
	var warnings_hidden := []
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(2560, 1080), Vector2i(3840, 2160)]:
		root.size = resolution
		for percent in HudStyle.SCALES:
			hud.choose_scale(percent)
			for hud_mode in HudStyle.MODES:
				hud.set_mode(hud_mode)
				for i in 3:
					await process_frame
				hud._refresh_warnings()
				hud._apply_scale()
				hud._set_message(hud.get_message())   # mesaj bandı yeni ölçekte yeniden sığdırılır (oyunda her yeni mesajda)
				for i in 2:
					await process_frame
				var problem := _layout_problem(hud)
				if problem != "":
					layout_failures.append("%dx%d %%%d %s: %s" % [resolution.x, resolution.y, percent, hud_mode, problem])
				if not (hud.warnings_row.is_visible_in_tree() and hud._warning_chips["lock"].visible):
					warnings_hidden.append("%dx%d %%%d %s" % [resolution.x, resolution.y, percent, hud_mode])
	_check("5 çözünürlük, 4 ölçek, 3 modda göstergeler ekranda, çakışma yok", layout_failures.is_empty(), layout_failures)
	_check("kritik uyarılar her normal modda görünür", warnings_hidden.is_empty(), warnings_hidden)
	root.size = Vector2i(1280, 720)
	hud.choose_scale(75)
	await process_frame
	var small_720: float = hud.root.scale.x
	root.size = Vector2i(1920, 1080)
	await process_frame
	_check("%75 ölçek 720p'de yazıyı okunamaz yapmaz (alt sınır), 1080p'de %75 uygulanır", small_720 >= 1.0
		and is_equal_approx(hud.root.scale.x, 0.75), [small_720, hud.root.scale.x])
	root.size = Vector2i(1280, 720)
	panel.lock_warning = false
	panel.energy_warning = false
	altitude_system.terrain_warning = false
	panel.set_process(true)

	# Yeniden açılış: mod, renk ve ölçek korunur
	OptionsService.save_hud_mode("minimal")
	OptionsService.save_hud_color("ice")
	OptionsService.save_hud_scale(125)
	var old_scene := scene
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "sample_basic", "ac_1", "normal")
	scene = await _wait_new_scene(old_scene)
	hud = scene._hud
	_check("yeniden açılışta mini harita büyük", hud.minimap == "large" and hud.minimap_buttons["large"].button_pressed, hud.minimap)
	_check("yeniden açılışta Minimal, buz mavisi, %125", hud.mode == "minimal" and hud.color_id == "ice" and hud.hud_scale == 125
		and HudStyle.primary == HudStyle.COLORS["ice"] and hud.root.scale == Vector2(1.25, 1.25)
		and hud.mode_buttons["minimal"].button_pressed and hud.color_buttons["ice"].button_pressed and hud.scale_buttons[125].button_pressed,
		[hud.mode, hud.color_id, hud.hud_scale])
	# Hangar: uçak park yerindeyken ekipmandaki düğme görünür, pencereyi açar; Esc pencereyi kapatır, menü açılmaz
	hud._process(0.0)
	_check("park yerinde Hangar düğmesi görünür", hud.hangar_button.visible and scene._aircraft.can_visit_hangar(), [])
	hud.hangar_button.pressed.emit()
	_check("Hangar düğmesi pencereyi açar", hud.hangar_panel.visible, [])
	hud._unhandled_input(_action(&"ui_cancel"))
	_check("Esc hangar penceresini kapatır, menüyü açmaz", not hud.hangar_panel.visible and not hud.pause_menu.visible, [])
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_OPTIONS)
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Görünen göstergeler ekranın içinde mi, birbirine biniyor mu (ekran koordinatlarında). Boş: sorun yok.
func _layout_problem(hud: CanvasLayer) -> String:
	var boxes := {
		"görev": hud.mission_box, "süre": hud.timer_box, "yön": hud.heading_tape, "uyarı": hud.warnings_row,
		"hız": hud.speed_tape, "irtifa": hud._right_column, "durum": hud.status_box, "uçuş": hud.flight_state_label,
		"ekipman": hud.equipment_box, "mesaj": hud._message_panel, "harita": hud._radar, "kısayol": hud.shortcut_row, "enerji bandı": hud.alert_band,
	}
	var screen := hud.get_viewport().get_visible_rect().grow(0.5)   # tuval (1280×720 tabanlı, genişlikte uzar)
	var names := boxes.keys().filter(func(key): return boxes[key].is_visible_in_tree())
	var problems := []
	for a in names.size():
		var rect_a := _screen_rect(boxes[names[a]])
		if not screen.encloses(rect_a):
			problems.append("%s ekran dışında %s" % [names[a], rect_a])
		for b in range(a + 1, names.size()):
			if rect_a.intersects(_screen_rect(boxes[names[b]])):
				problems.append("%s/%s" % [names[a], names[b]])
	return ", ".join(problems)


## Kalıcı göstergelerin (uyarı ve mesaj hariç) kutu birleşiminin ekrana oranı; 4 piksellik ızgarada sayılır.
func _hud_area(hud: CanvasLayer, with_map: bool) -> float:
	var controls: Array = [hud.mission_box, hud.timer_box, hud.heading_tape, hud.speed_tape, hud.altitude_tape,
		hud.altitude_levels, hud.status_box, hud.flight_state_label, hud.equipment_box, hud.shortcut_row]
	if with_map:
		controls.append(hud._radar)
	var screen := hud.get_viewport().get_visible_rect()
	var cell := 4.0
	var covered := {}
	for control in controls:
		if not control.is_visible_in_tree():
			continue
		var rect := _screen_rect(control).intersection(screen)
		for x in range(int(rect.position.x / cell), int(ceil(rect.end.x / cell))):
			for y in range(int(rect.position.y / cell), int(ceil(rect.end.y / cell))):
				covered[Vector2i(x, y)] = true
	return covered.size() * cell * cell / screen.get_area()


func _screen_rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


## Aynı adlı sahne yeniden açılınca ad değişebilir; mevcut sahnenin değişmesini bekler.
func _wait_new_scene(old_scene: Node) -> Node:
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene != old_scene and current_scene.is_node_ready():
			for j in 3:
				await process_frame
			return current_scene
	return null


func _wait_scene(scene_name: String) -> Node:
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with(scene_name):
			for j in 3:
				await process_frame
			return current_scene
	return null


func _run(scene: Node, seconds: float) -> void:
	for i in int(seconds * 10.0):
		for step in scene._clock.steps(0.1 / maxf(1.0, scene._clock.multiplier)):
			scene._advance(step)
		scene.refresh_view()


func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
