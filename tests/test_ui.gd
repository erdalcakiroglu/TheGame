extends SceneTree
## Gösterge paneli, hedef bilgisi, kontrol yardımı ve "Doldur" testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_ui.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const InstrumentPanel := preload("res://scripts/ui/instrument_panel.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")

var _failed := 0
var _total := 0


func _init() -> void:
	SceneFlow.allow_3d = false   # bu testler 2D görev sahnesini sınar
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	Texts.load_locale("tr")
	_check("pusula: 0 K, 90 D, 270 B, 359 K", InstrumentPanel.wind_name(0) == "K" and InstrumentPanel.wind_name(90) == "D" and InstrumentPanel.wind_name(270) == "B" and InstrumentPanel.wind_name(359) == "K", [])

	SceneFlow.start_mission(self, catalog, {"light": 2}, "cloudy", "three_targets")
	for i in 3:
		await process_frame
	var scene := current_scene
	scene.set_process(false)   # oyun zamanını test ilerletir
	var panel: PanelContainer = scene._hud.instrument_panel
	var aircraft: Node2D = scene._aircraft
	panel.refresh()
	_check("başlangıç: üste, hız 0, yükseklik 0", panel.get_value_text("state") == "Üste" and panel.get_value_text("speed") == "0 km/sa" and panel.get_value_text("altitude") == "0 m", panel.get_value_text("state"))
	_check("hava ve rüzgar", panel.get_value_text("weather") == "Bulutlu" and panel.get_value_text("wind") == "24 km/sa KB (315°)", panel.get_value_text("wind"))
	aircraft.command_move(aircraft.position + Vector2(400, 0))
	scene._clock.elapsed += 2.0
	aircraft.tick(2.0)
	panel.refresh()
	_check("kalkışta kuzeye, KB rüzgarı karşıdan: 119 km/sa", panel.get_value_text("speed") == "119 km/sa", panel.get_value_text("speed"))
	_check("2 sn'de 1600 m'ye tırmanır", panel.get_value_text("altitude") == "1600 m", panel.get_value_text("altitude"))
	_check("kalkış pist yönünde (kuzey)", panel.get_value_text("heading") == "000° K", panel.get_value_text("heading"))
	_check("üs mesafesi ve uçuş süresi", panel.get_value_text("base") == "73 birim" and panel.get_value_text("endurance") == "98 sn", [panel.get_value_text("base"), panel.get_value_text("endurance")])
	panel.refresh()
	_check("oyun zamanı ilerlemezse yükseklik sabit", panel.get_value_text("altitude") == "1600 m", [])
	scene._clock.elapsed += 20.0
	panel.refresh()
	_check("seyir yüksekliğinde durur", panel.get_value_text("altitude") == "4000 m", panel.get_value_text("altitude"))

	# İniş: son yaklaşmada yükseklik kademeli düşer, teker koyunca 0
	aircraft.command_move(aircraft.get_base_position())
	var samples: Array = []
	var speeds: Array = []
	var landed_altitude := -1.0
	for i in 900:
		scene._clock.elapsed += 0.1
		aircraft.tick(0.1)
		panel.refresh()
		if aircraft.is_docked():
			landed_altitude = panel.altitude
			break
		samples.append(panel.altitude)
		speeds.append(aircraft.get_airspeed())
	var slowing := true
	for i in range(1, speeds.size()):
		if speeds[i] > speeds[i - 1] + 0.5:
			slowing = false
	_check("inişte hız 40'tan iniş hızına (20) orantılı düşer", slowing and speeds[0] == 40.0 and speeds[-1] < 22.0, [speeds.slice(0, 3), speeds.slice(-3)])
	var falling := true
	var biggest_drop := 0.0
	for i in range(1, samples.size()):
		if samples[i] > samples[i - 1] + 0.01:
			falling = false
		biggest_drop = maxf(biggest_drop, samples[i - 1] - samples[i])
	_check("inişte yükseklik hiç artmadan düşer", samples.size() > 50 and falling and samples[0] > 3500.0, [samples.size(), samples.slice(0, 5)])
	_check("alçalma yavaş yavaş (0,1 sn'de en çok 250 m)", biggest_drop < 250.0, biggest_drop)
	_check("teker koymadan hemen önce yere yakın", samples.size() > 0 and samples[-1] < 150.0, samples.slice(-3))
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
	aircraft.position = sam.position + Vector2(0, 600)
	panel.refresh()
	_check("menzil dışında tehdit yok", not panel.threat_warning, [])
	aircraft.position = sam.position + Vector2(0, 250)
	panel.refresh()
	panel.refresh()
	_check("menzile girince tehdit, sinyal bir kez (sisli savunma dahil)", panel.threat_warning and threats[0] == 1 and not sam.visible, [threats, sam.visible])
	sam.advance_lock(1.0)
	panel.refresh()
	_check("kilitlenirken lamba KİLİTLENİYOR yazar", panel.lock_warning and panel._threat_lamp.text == "● KİLİTLENİYOR %d" % ceili(sam.lock_left), panel._threat_lamp.text)
	sam.visible = true
	var camera: Camera2D = scene._camera
	var old_zoom := camera.zoom
	var scales := []
	for zoom in [0.35, 2.0]:
		camera.zoom = Vector2.ONE * zoom
		for i in 3:
			await process_frame
		scales.append(sam._label_zoom)
	_check("harita yazıları yakınlaştırmaya göre yeniden ölçeklenir", is_equal_approx(scales[0], 0.35) and is_equal_approx(scales[1], 2.0), scales)
	camera.zoom = old_zoom
	sam.visible = false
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
	var controller: Node = scene._command_controller
	var target: Node2D = scene._ground_objects[0]
	var defense: Node2D = scene._air_defenses[0]
	_check("başta kapalı", not info.visible, [])
	aircraft.select()
	controller.left_click(target.position)
	_check("sisli nesne bilgi vermez", not info.visible, info.get_text())
	target.visible = true
	defense.visible = true
	aircraft.select()
	controller.left_click(target.position)
	_check("nesne bilgisi: ad, can, mühimmat seçilmedi", info.visible and info.get_text().contains("Depo") and info.get_text().contains("100/100") and info.get_text().contains("Mühimmat seçilmedi"), info.get_text())
	_check("bilgi tıklaması araç seçimini korur", aircraft.is_selected, [])
	aircraft.select_munition("light")
	aircraft.position = target.position + Vector2(100, 0)
	info.refresh()
	_check("menzilde yazar", info.get_text().contains("MAM-C: menzilde"), info.get_text())
	aircraft.position = target.position + Vector2(300, 0)
	info.refresh()
	_check("menzil dışı yazar", info.get_text().contains("MAM-C: menzil dışı"), info.get_text())
	controller.left_click(defense.position)
	_check("savunma bilgisi", info.get_text().contains("Menzili 300, isabet %65, hasar 30"), info.get_text())
	controller.left_click(Vector2(100, 100))
	_check("boşluk tıklaması: panel kapanır, seçim kalkar", not info.visible and not aircraft.is_selected, [])

	var help: PanelContainer = scene._hud.controls_help
	_check("yardım başta kapalı", not help.visible, [])
	help.toggle()
	_check("yardım açılır", help.visible, [])

	SceneFlow.go_to_preparation(self, catalog)
	for i in 3:
		await process_frame
	var prep := current_scene
	var slots := int(catalog.get_aircraft("uav_01")["game_stats"]["equipment_slots"])
	prep._change_count("standard", 1)
	prep._fill_buttons["light"].pressed.emit()
	_check("doldur: kalan kapasite hafifle dolar", int(prep._loadout["light"]) == slots - 2, prep._loadout)
	_check("dolunca doldur kapalı", prep._fill_buttons["light"].disabled and prep._fill_buttons["standard"].disabled, [])

	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
