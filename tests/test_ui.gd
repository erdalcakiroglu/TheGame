extends SceneTree
## Gösterge paneli, hedef bilgisi, kontrol yardımı ve "Doldur" testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_ui.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const InstrumentPanel := preload("res://scripts/ui/instrument_panel.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
## Gerçek ayar dosyasına dokunulmaz.
const TEST_OPTIONS := "user://test_ui_options.json"
const SaveService := preload("res://scripts/core/save_service.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const TEST_SAVE := "user://test_ui_save.json"   # gerçek kayda dokunulmaz
const Texts := preload("res://scripts/core/texts.gd")

var _failed := 0
var _total := 0


func _init() -> void:
	OptionsService.path = TEST_OPTIONS
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	DirAccess.remove_absolute(TEST_OPTIONS)
	SaveService.path = TEST_SAVE
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	load("res://tests/fixed_balance.gd").pin_scenarios(catalog)
	SaveService.save(FleetState.new_game(catalog))
	Texts.load_locale("tr")
	_check("pusula: 0 K, 90 D, 270 B, 359 K", InstrumentPanel.wind_name(0) == "K" and InstrumentPanel.wind_name(90) == "D" and InstrumentPanel.wind_name(270) == "B" and InstrumentPanel.wind_name(359) == "K", [])

	await process_frame
	root.size = Vector2i(1280, 720)   # ekransız çalışmada pencere 64×64 kalır; HUD yerleşimi gerçek boyda ölçülür
	SceneFlow.start_mission(self, catalog, {"light": 2}, "cloudy", "sample_standard")
	for i in 3:
		await process_frame
	var scene := current_scene
	scene.set_process(false)   # oyun zamanını test ilerletir
	var panel: PanelContainer = scene._hud.instrument_panel
	var aircraft: Node2D = scene._aircraft
	panel.refresh()
	_check("başlangıç: üste, hız 0, yükseklik 0", panel.get_value_text("state") == "Üste" and panel.get_value_text("speed") == "0 km/sa" and panel.get_value_text("altitude") == "0 m · Alçak", [panel.get_value_text("state"), panel.get_value_text("altitude")])
	_check("hava ve rüzgar", panel.get_value_text("weather") == "Bulutlu" and panel.get_value_text("wind") == "24 km/sa KB (315°)", panel.get_value_text("wind"))
	aircraft.command_move(aircraft.position + Vector2(400, 0))
	for i in 20:
		scene._clock.elapsed += 0.1
		aircraft.tick(0.1)
		scene.altitude.tick(0.1)
	panel.refresh()
	_check("kalkışta kuzeye, KB rüzgarı karşıdan: 169 km/sa", panel.get_value_text("speed") == "169 km/sa", panel.get_value_text("speed"))
	var climbing: String = panel.get_value_text("altitude")
	_check("kalkışta tırmanır", panel.altitude > 0.0 and panel.altitude < 3050.0, climbing)
	_check("kalkış pist yönünde (kuzey)", panel.get_value_text("heading") == "000° K", panel.get_value_text("heading"))
	_check("üs mesafesi ve uçuş süresi", panel.get_value_text("base") == "73 birim" and panel.get_value_text("endurance") == "19:58", [panel.get_value_text("base"), panel.get_value_text("endurance")])
	panel.refresh()
	_check("oyun zamanı ilerlemezse yükseklik sabit", panel.get_value_text("altitude") == climbing, [])
	scene.altitude.set_level(2)   # kalkış Alçak'a çıkar; oyuncu Orta'yı seçer
	for i in 100:
		scene._clock.elapsed += 0.1
		aircraft.tick(0.1)
		scene.altitude.tick(0.1)
	panel.refresh()
	_check("seçili kademede durur", absf(panel.altitude - 3050.0) < 30.0, panel.get_value_text("altitude"))

	# İniş: son yaklaşmada yükseklik kademeli düşer, teker koyunca 0
	aircraft.command_move(aircraft.get_base_position())
	var samples: Array = []
	var speeds: Array = []
	var landed_altitude := -1.0
	var refused := false
	var rollout: Array = []   # pistte yavaşlarken: [üs noktasına kalan yol, hız, yükseklik]
	for i in 900:
		scene._clock.elapsed += 0.1
		aircraft.tick(0.1)
		scene.altitude.tick(0.1)
		panel.refresh()
		if aircraft.is_docked():
			landed_altitude = panel.altitude
			break
		samples.append(panel.altitude)
		speeds.append(aircraft.get_airspeed())
		if aircraft.phase == aircraft.Phase.ROLLOUT:
			if rollout.is_empty():
				refused = not aircraft.command_move(aircraft.position + Vector2(400, 0)) \
					and not aircraft.command_steer(1.0) and aircraft.phase == aircraft.Phase.ROLLOUT
			rollout.append([aircraft.get_landing_distance(), aircraft.get_airspeed(), panel.altitude])
	var braking := rollout.size() > 20
	for i in range(1, rollout.size()):
		if rollout[i][1] > rollout[i - 1][1] + 0.01 or rollout[i][2] > 1.0:
			braking = false
	_check("pistin başında teker koyar, yavaşlayıp üs noktasında durur", braking and rollout[0][0] > 50.0
		and rollout[-1][1] < 6.0 and aircraft.position == aircraft.get_base_position(),
		[rollout.size(), rollout.slice(0, 2), rollout.slice(-2)])
	_check("pistte yavaşlarken komut ve elle yönlendirme reddedilir", refused, [])
	var slowing := true
	for i in range(1, speeds.size()):
		if speeds[i] > speeds[i - 1] + 0.5:
			slowing = false
	_check("inişte hız 40'tan iniş hızına (20) orantılı düşer", slowing and speeds[0] == 40.0 and speeds[-1] < 22.0, [speeds.slice(0, 3), speeds.slice(-3)])
	_check("inişte yükseklik kademeden yere iner", samples.size() > 50 and samples.max() > 2000.0 and samples[-1] < 800.0,
		[samples.size(), samples.slice(0, 3), samples.slice(-3)])
	_check("indiği anda yükseklik 0", landed_altitude == 0.0, landed_altitude)
	_check("yerde yatış hedefi 0", not aircraft.is_airborne(), [])
	aircraft.tick(30.0)   # ikmal biter
	aircraft.command_move(aircraft.position + Vector2(400, 0))
	aircraft.tick(1.0)

	# Yapay ufuk: sağa dönüşte sola yatar, düz uçuşta düzelir
	aircraft.command_move(aircraft.position + Vector2(500, 0))
	var most := 0.0
	for i in 80:
		scene._clock.elapsed += 0.1
		aircraft.tick(0.1)
		panel.refresh()
		most = minf(most, panel.gauges.roll)
	_check("sağa dönerken ufuk sola yatar", most <= -25.0, most)
	for i in 15:
		scene._clock.elapsed += 0.1
		aircraft.tick(0.1)
		panel.refresh()
	_check("düz uçuşta ufuk düzelir", absf(panel.gauges.roll) < 3.0, panel.gauges.roll)

	# Rüzgar: karşıdan yavaşlatır, arkadan hızlandırır, yandan etkisiz
	aircraft.set_wind(20.0, 0.0, 0.005, 0.5)
	_check("karşı rüzgar (kuzeye) yavaşlatır", is_equal_approx(aircraft.get_ground_speed(Vector2.UP), 36.0), aircraft.get_ground_speed(Vector2.UP))
	_check("arka rüzgar (güneye) hızlandırır", is_equal_approx(aircraft.get_ground_speed(Vector2.DOWN), 44.0), [])
	_check("yan rüzgar etkisiz", is_equal_approx(aircraft.get_ground_speed(Vector2.RIGHT), 40.0), [])
	aircraft.set_wind(500.0, 0.0, 0.005, 0.5)
	_check("en düşük hız sınırı", is_equal_approx(aircraft.get_ground_speed(Vector2.UP), 20.0), [])

	# Pusula ve uyarılar
	var threats := [0]
	panel.threat_started.connect(func(): threats[0] += 1)
	var sam: Node2D = scene._air_defenses[0]
	scene.altitude.altitude = 200.0   # SUNGUR tavanının hemen altında (TB2, yaklaşık 3.900 m)
	aircraft.position = sam.position + Vector2(0, 900)
	panel.refresh()
	_check("menzil dışında tehdit yok", not panel.threat_warning, [])
	aircraft.position = sam.position + Vector2(0, 250)
	panel.refresh()
	panel.refresh()
	_check("menzile girince tehdit, sinyal bir kez (sisli savunma dahil)", panel.threat_warning and threats[0] == 1 and not sam.visible, [threats, sam.visible])
	sam.advance_lock(1.0)
	panel.refresh()
	_check("kilitlenirken lamba KİLİTLENİYOR yazar", panel.lock_warning and panel._threat_lamp.text == "● KİLİTLENİYOR %d" % ceili(sam.lock_left), panel._threat_lamp.text)
	sam.advance_lock(5.0)
	panel.refresh()
	_check("kilit tamamlanınca TEHDİT", not panel.lock_warning and panel._threat_lamp.text == "● TEHDİT", panel._threat_lamp.text)
	sam.reset_lock()
	sam.set_dormant(330.0)
	panel.refresh()
	_check("kapalı savunma tehdit uyarısı vermez", not panel.threat_warning, [])
	sam.activate()
	panel.refresh()
	sam.apply_damage(1000)
	panel.refresh()
	_check("savunma devre dışı: tehdit söner", not panel.threat_warning, [])
	sam.repair(1000)
	_check("enerji yüksekken uyarı yok", not panel.energy_warning, aircraft.energy)
	var saved: float = aircraft.energy
	aircraft.energy = 30.0
	panel.refresh()
	_check("enerji 35 altında uyarı", panel.energy_warning, [])
	aircraft.energy = saved
	aircraft.position = aircraft.get_base_position() + Vector2(300, 0)
	panel.refresh()
	_check("pusulada üs yönü batı", is_equal_approx(panel.gauges.home_bearing, 270.0), panel.gauges.home_bearing)

	# Hedef bilgisi
	var info: PanelContainer = scene._hud.target_info
	var target: Node2D = scene._ground_objects[0]
	var defense: Node2D = scene._air_defenses[0]
	_check("başta kapalı", not info.visible, [])
	scene.inspect_at(_screen_of(scene, target))
	_check("sisli nesne bilgi vermez", not info.visible, info.get_text())
	target.visible = true
	defense.visible = true
	scene.inspect_at(_screen_of(scene, target))
	_check("nesne bilgisi: ad, can, varsayılan mühimmatın menzil durumu", info.visible and info.get_text().contains("Depo") and info.get_text().contains("100/100")
		and aircraft.selected_munition_id != "" and not info.get_text().contains("Mühimmat seçilmedi"), info.get_text())
	var default_munition: String = aircraft.selected_munition_id
	aircraft.selected_munition_id = ""
	info.refresh()
	_check("seçim yoksa mühimmat seçilmedi yazar", info.get_text().contains("Mühimmat seçilmedi"), info.get_text())
	aircraft.selected_munition_id = default_munition
	_check("bilgi tıklaması araç seçimini korur", aircraft.is_selected, [])
	aircraft.select_munition("light")
	aircraft.position = target.position + Vector2(170, 0)   # asgari menzil (130) ile alçaktaki azami (216) arası
	info.refresh()
	_check("menzilde yazar", info.get_text().contains("MAM-C: menzilde"), info.get_text())
	aircraft.position = target.position + Vector2(500, 0)
	info.refresh()
	_check("menzil dışı yazar", info.get_text().contains("MAM-C: menzil dışı"), info.get_text())
	scene.inspect_at(_screen_of(scene, defense))
	_check("savunma bilgisi", info.get_text().contains("Menzili 360 birim, tavan 4000 m, isabet %55, hasar 25"), info.get_text())
	scene.inspect_at(_screen_of(scene, defense) + Vector2(400, 200))
	_check("boşluk tıklaması: panel kapanır, tek araç seçili kalır", not info.visible and aircraft.is_selected, [])

	var help: PanelContainer = scene._hud.controls_help
	_check("yardım başta kapalı", not help.visible, [])
	help.toggle()
	_check("yardım açılır", help.visible, [])

	# Arayüz düzeltmeleri (KURALLAR §60)
	var hud: CanvasLayer = scene._hud
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	hud._unhandled_input(escape)
	_check("Esc yardımı kapatır", not help.visible, [])
	target.visible = true
	info.show_target(target)
	hud._unhandled_input(escape)
	_check("Esc hedef bilgisini kapatır", not info.visible, [])
	info.show_target(target)
	var screen_size: Vector2 = info.get_viewport_rect().size
	var box: Rect2 = info.get_global_rect()
	_check("hedef bilgisi sağ altta, alt şeridin üstünde", info.anchor_top == 1.0 and box.end.x <= screen_size.x
		and box.end.y <= screen_size.y - 50.0 and box.position.y > screen_size.y / 2.0 - 100.0, [box, screen_size])
	info.show_target(null)
	_check("onay penceresi Türkçe", hud.abandon_dialog.title == "Görevi Bırak" and hud.abandon_dialog.get_ok_button().text == "Görevi Bırak"
		and hud.abandon_dialog.get_cancel_button().text == "Devam Et", [hud.abandon_dialog.title, hud.abandon_dialog.get_ok_button().text])
	hud.show_message("Deneme mesajı")
	await process_frame   # Yeni metnin genişliği yerleşime yansısın.
	_check("mesaj bandı görünür ve metni taşır", hud.get_message() == "Deneme mesajı" and hud._message_panel.visible, hud.get_message())
	var middle: float = hud._message_panel.get_global_rect().get_center().x
	_check("mesaj bandı üst ortada", absf(middle - screen_size.x / 2.0) < 2.0, [middle, screen_size.x])
	hud._set_message("")
	_check("boş mesajda bant gizli", not hud._message_panel.visible, [])

	SceneFlow.go_to_preparation(self, catalog)
	for i in 3:
		await process_frame
	var prep := current_scene
	var slots := int(catalog.get_aircraft("uav_tb2")["game_stats"]["equipment_slots"])
	prep.change_count("standard", 1)
	prep.fill_with("light")
	_check("doldur: kalan kapasite hafifle dolar", int(prep.loadout["light"]) == slots - 2, prep.loadout)
	_check("dolunca doldur kapalı", prep.munition_rows["light"]["fill"].disabled and prep.munition_rows["standard"]["fill"].disabled, [])

	# Sonuç ekranı: kapalı "Tekrar Dene"nin nedeni yazar
	var result := {"success": true, "mission_id": "sample_standard", "difficulty_id": "normal", "reason": "objectives_done",
		"elapsed": 100, "aircraft_hp": 60, "aircraft_max_hp": 100, "energy_left": 50, "objective": "strike",
		"targets_down": 3, "targets_total": 3, "munitions_used": {"light": 2}, "score": 200, "seed": 1, "aircraft_uid": "ac_1",
		"fleet": {"status": "damaged", "name": "İHA-01", "repair_days": 2, "others": [], "delivery_days": 0,
			"reward": 200, "ammo_cost": 0, "repair_cost": 80, "credits": 900}}
	SceneFlow.go_to_results(self, result, catalog, {"light": 2}, "clear")
	for i in 3:
		await process_frame
	var lines: Array = current_scene.find_children("*", "Label", true, false).map(func(l): return l.text)
	_check("sonuç: tamirdeki uçak için neden yazar", lines.has("İHA-01 tamirde: tekrar denemek için üsten başka bir uçak seç."), lines)

	# Komuta Merkezi: "Sonraki Gün" raporu
	var state: RefCounted = FleetState.new_game(catalog)
	state.aircraft[0]["repair_days"] = 1
	state.aircraft[0]["hp"] = 10
	SaveService.save(state)
	SceneFlow.go_to_base(self, catalog)
	for i in 3:
		await process_frame
	current_scene._on_next_day()
	_check("sonraki gün raporu: tamiri biten uçak", current_scene.last_report == "Gün 2 başladı: 1 uçak tamirden çıktı.",
		current_scene.last_report)
	for path in [TEST_SAVE, TEST_SAVE + ".old", TEST_SAVE + ".bak", TEST_SAVE + ".tmp"]:
		DirAccess.remove_absolute(path)

	print("\n%d test, %d başarısız" % [_total, _failed])
	DirAccess.remove_absolute(TEST_OPTIONS)
	quit(1 if _failed > 0 else 0)


## Kamerayı noktaya kuş bakışı çevirir ve nesnenin ekran noktasını döndürür.
func _screen_of(scene: Node, target: Node2D) -> Vector2:
	var view: Node3D = scene.target_views[target.instance_id]
	scene.refresh_view()
	var rig: Node3D = scene.camera_rig
	rig.set_chase(false)
	rig._focus = view.position
	rig._follow = false
	rig._distance = 260.0
	rig._apply()
	return rig.camera.unproject_position(view.get_aim_point())


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
