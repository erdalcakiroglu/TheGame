extends SceneTree
## UI-07 (HUD-02–04): yeni görev HUD'u. Yeni arayüz seçiliyken görev sahnesi ModernHud kurar; değerler eski
## gösterge paneliyle aynıdır; mühimmat, zaman hızı, Esc menüsü (duraklatma ve geri dönüş), görevi bırakma,
## 359→000 yön sarması ve 720p/1080p yerleşim (çakışma yok, ekrandan taşma yok).

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const ModernHud := preload("res://scripts/ui/hud/modern_hud.gd")
const HeadingTape := preload("res://scripts/ui/hud/heading_tape.gd")

const TEST_SAVE := "user://test_modern_hud_save.json"
const TEST_OPTIONS := "user://test_modern_hud_options.json"

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = TEST_SAVE
	OptionsService.path = TEST_OPTIONS
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_OPTIONS)
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	Texts.load_locale(str(catalog.settings["locale"]))
	SaveService.load_or_create(catalog)

	# Yön şeridi tek başına: 359 → 000 sarması
	var tape: Control = HeadingTape.new()
	root.add_child(tape)
	tape.set_heading(359.6)
	var wrapped: String = tape.get_text()
	tape.set_heading(-1.0)
	_check("yön 359.6 → 000°, -1 → 359°", wrapped == "000°" and tape.get_text() == "359°", [wrapped, tape.get_text()])
	tape.queue_free()

	OptionsService.save_ui_style("modern")
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "first_sortie", "ac_1", "normal")
	var scene: Node = await _wait_scene("MissionScene")
	_check("görev sahnesi açılır", scene != null, [])
	if scene == null:
		_finish()
		return
	var hud: CanvasLayer = scene._hud
	_check("yeni arayüzde ModernHud kurulur", hud.get_script() == ModernHud, hud.get_script())
	_check("eski gösterge paneli gizli veri kaynağıdır", hud.instrument_panel != null and not hud.instrument_panel.visible, [])
	_check("içeriden görünümün eski uçuş göstergesi açılmaz", not hud.shows_flight_hud(), [])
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
	_check("yön şeridi panel yönünü gösterir", hud.heading_tape.get_text() == "%03d°" % panel.heading_deg,
		[hud.heading_tape.get_text(), panel.heading_deg])
	_check("uçuş durumu paneldeki durumla aynı", hud.flight_state_label.text == panel.get_value_text("state").to_upper(),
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
	_check("ses ve görüntü ayarları menüde", hud.volume_control != null and hud.pause_menu.is_ancestor_of(hud.volume_control)
		and hud.pause_menu._settings.get_child_count() == 2, hud.pause_menu._settings.get_child_count())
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

	# Yerleşim: 720p ve 1080p'de göstergeler ekranda, birbirine binmez
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		hud.show_message("Uzun bir olay mesajı: hedef vuruldu, savunma ateş etti, uçak üsse dönüyor ve ikmal bekliyor.")
		for i in 3:
			await process_frame
		var boxes := {
			"görev": hud.mission_box, "süre": hud.timer_box, "yön": hud.heading_tape, "hız": hud.speed_tape,
			"irtifa": hud.altitude_tape, "durum": hud.status_box, "ekipman": hud.equipment_box, "mesaj": hud._message_panel,
		}
		var screen := Rect2(Vector2.ZERO, Vector2(resolution))
		var outside := []
		var overlaps := []
		var names := boxes.keys()
		for a in names.size():
			var rect_a: Rect2 = boxes[names[a]].get_global_rect()
			if not screen.encloses(rect_a):
				outside.append(names[a])
			for b in range(a + 1, names.size()):
				if rect_a.intersects(boxes[names[b]].get_global_rect()):
					overlaps.append("%s/%s" % [names[a], names[b]])
		_check("%dx%d: göstergeler ekranda, çakışma yok" % [resolution.x, resolution.y], outside.is_empty() and overlaps.is_empty(),
			[outside, overlaps])
	_finish()


func _finish() -> void:
	OptionsService.save_ui_style("classic")
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_OPTIONS)
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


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
