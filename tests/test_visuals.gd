extends SceneTree
## Uçak siluetleri ve görsel efekt testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_visuals.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const AircraftShapes := preload("res://scripts/entities/aircraft_shapes.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const Texts := preload("res://scripts/core/texts.gd")
const MapView := preload("res://scripts/entities/map_view.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CommandBackground := preload("res://scripts/ui/command_background.gd")

var _failed := 0
var _total := 0


func _init() -> void:
	SceneFlow.allow_3d = false   # bu testler 2D görev sahnesini sınar
	SaveService.path = "user://test_save.json"
	OptionsService.path = "user://test_options.json"
	OptionsService.save_volume_percent(100)
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	Texts.load_locale("tr")

	for id in AircraftShapes.IDS:
		var shape := AircraftShapes.get_shape(id)
		_check("%s: parçalar çizilebilir" % id, not shape["parts"].is_empty()
			and shape["parts"].all(func(p): return not Geometry2D.triangulate_polygon(p).is_empty()), shape)
	var used := {}
	for aircraft in catalog.get_all_aircraft():
		used[aircraft["visual"]["shape"]] = true
	_check("beş uçağın silueti farklı", used.size() == 5, used.keys())

	await _test_theme(catalog)
	_test_terrain(catalog)

	SceneFlow.start_mission(self, catalog, {"light": 3}, "clear", "three_targets")
	for i in 3:
		await process_frame
	var scene := current_scene
	scene.set_process(false)
	var effects: Node2D = scene._effects
	effects.set_process(false)
	var aircraft: Node2D = scene._aircraft
	var target: Node2D = scene._ground_objects[0]
	var defense: Node2D = scene._air_defenses[0]
	var shot := {"ok": true, "hit": true, "target_id": target.instance_id}
	scene._on_attack_effect(shot)
	_check("isabette iz ve patlama noktası", effects.count("munition") == 1 and effects.count("impact") == 1, effects.effects)
	shot["hit"] = false
	scene._on_attack_effect(shot)
	_check("ıskada hedefin yanında toz", effects.count("miss") == 1 and effects.effects.back()["from"] != target.position, effects.effects.back())
	var before: int = effects.effects.size()
	scene._on_attack_effect({"ok": false, "hit": false, "target_id": target.instance_id})
	_check("reddedilen atışta efekt yok", effects.effects.size() == before, [])

	effects.effects.clear()
	defense.visible = false
	scene._on_defense_effect({"defense_id": defense.instance_id, "hit": true})
	_check("görülmemiş savunma yerini belli etmez", effects.count("munition") == 0 and effects.count("aircraft_hit") == 1, effects.effects)
	defense.visible = true
	scene._on_defense_effect({"defense_id": defense.instance_id, "hit": false})
	_check("görülen savunmadan mühimmat çıkar", effects.count("munition") == 1, effects.effects)
	effects.effects.clear()
	shot["hit"] = true
	scene._on_attack_effect(shot)
	var impact: Dictionary = effects.effects.back()
	_check("isabet efekti mühimmatın varışını bekler", impact["age"] < 0.0 and -impact["age"] == effects.effects[0]["duration"], effects.effects)

	await _test_window_and_dialog(scene)
	_test_sound_timing(scene)
	_test_motion(scene)

	effects.effects.clear()
	target.apply_damage(9999)
	_check("devre dışı kalan hedef patlar", effects.count("explosion") == 1, effects.effects)
	effects.advance(5.0)
	_check("efektler süresi dolunca silinir", effects.effects.is_empty(), effects.effects)

	# Uçak düşünce sonuç ekranı kısa süre bekler, enkaz patlaması görülür.
	aircraft.apply_damage(9999)
	scene._controller.check()
	for i in 3:
		await process_frame
	_check("düşüşte patlama görünür, sahne hemen değişmez", current_scene == scene and effects.count("explosion") == 1
		and effects.run_while_paused, [current_scene.name, effects.effects])
	var ended_at: float = scene._clock.elapsed
	scene._clock.set_speed(5.0)
	scene._process(0.5)
	_check("görev bitince zaman düğmesi oyunu ilerletmez", scene._clock.elapsed == ended_at, [ended_at, scene._clock.elapsed])
	await create_timer(float(catalog.settings["ui_settings"]["wreck_delay_seconds"]) + 0.5).timeout
	for i in 3:
		await process_frame
	_check("bekleme sonrası sonuç ekranı", current_scene.name == "ResultsScreen", current_scene.name)

	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## F11 eylemi ve düğümü hazırdır; görevi bırakma onayı açıkken oyun durur, vazgeçince eski hıza döner.
func _test_window_and_dialog(scene: Node) -> void:
	WindowControls.ensure(self)
	WindowControls.ensure(self)
	await process_frame
	var keys: Array = InputMap.action_get_events(&"fullscreen_toggle").map(func(e): return e.physical_keycode)
	_check("F11 tam ekran eylemi tanımlı, düğüm tek", keys.has(KEY_F11)
		and root.get_children().filter(func(n): return n.get_script() == WindowControls).size() == 1, keys)
	var hud: Node = scene._hud
	scene._clock.set_speed(2.0)
	hud.abandon_button.pressed.emit()
	_check("onay penceresi açılınca oyun durur", hud.abandon_dialog.visible and scene._clock.is_paused(), scene._clock.multiplier)
	hud.abandon_dialog.hide()
	hud.abandon_dialog.canceled.emit()
	_check("vazgeçince önceki hıza döner", scene._clock.multiplier == 2.0, scene._clock.multiplier)
	scene._clock.set_speed(0.0)
	hud.abandon_button.pressed.emit()
	hud.abandon_dialog.hide()
	hud.abandon_dialog.canceled.emit()
	_check("duraklatılmışken açılan pencere oyunu başlatmaz", scene._clock.is_paused(), scene._clock.multiplier)
	scene._clock.set_speed(1.0)


## İsabet ve patlama sesi mühimmat varınca çalar; duraklatınca bekler.
func _test_sound_timing(scene: Node) -> void:
	var effects: Node2D = scene._effects
	effects.effects.clear()
	effects.advance(5.0)
	var heard: Array = []
	var listener := func(id: String): heard.append(id)
	scene._sfx.played.connect(listener)
	scene._sfx.muted = false
	var target: Node2D = scene._ground_objects[0]
	var flight: float = effects.flight_time(scene._aircraft.position, target.position)
	scene._command_controller._combat.attack_resolved.emit({"ok": true, "hit": true, "reason": "", "munition_id": "mam_c", "target_id": target.instance_id,
		"target_name": target.display_name, "damage": 1, "hit_chance": 85.0, "roll": 1.0, "target_hp": target.hp,
		"target_max_hp": target.max_hp, "target_disabled": false, "distance": 100, "range": 180})
	_check("atış anında yalnızca fırlatma sesi", heard == ["launch"], heard)
	heard.clear()
	scene._clock.set_speed(0.0)
	effects._process(5.0)
	_check("duraklatınca ses bekler", heard.is_empty(), heard)
	scene._clock.set_speed(1.0)
	effects.advance(flight - 0.05)
	_check("mühimmat yoldayken ses yok", heard.is_empty(), heard)
	effects.advance(0.1)
	_check("varışta isabet sesi", heard == ["hit"], heard)
	heard.clear()
	var other: Node2D = scene._ground_objects[2]
	other.apply_damage(9999)
	_check("patlama sesi hemen çalmaz", not heard.has("explosion"), heard)
	effects.advance(1.0)
	_check("patlama sesi varışta", heard == ["explosion"], heard)
	scene._sfx.played.disconnect(listener)


## Gölge ve iz yalnızca uçuşta; duman vurulan nesnede ve hasarlı uçakta.
func _test_motion(scene: Node) -> void:
	var motion: Node2D = scene._motion
	motion.set_process(false)
	var aircraft: Node2D = scene._aircraft
	_check("yerde gölge ayrılmaz, iz yok", aircraft.get_visual_lift() == 0.0 and motion.trail.is_empty(), [])
	var base: Vector2 = aircraft.position
	aircraft.command_move(base + Vector2(0, -500))
	for i in 240:
		aircraft.tick(0.05)
		motion.advance(0.05)
	_check("uçuşta gölge ayrılır ve iz uzar", aircraft.get_visual_lift() == 1.0 and motion.trail.size() > 10,
		[aircraft.get_visual_lift(), motion.trail.size()])
	_check("iz sınırlı uzunlukta", motion._trail_length() <= motion.TRAIL_LENGTH, motion._trail_length())
	_check("sağlam uçak duman çıkarmaz", not motion.is_damage_smoking(), aircraft.hp)
	var hp: int = aircraft.hp
	aircraft.hp = 1
	_check("ağır hasarlı uçak duman çıkarır", motion.is_damage_smoking(), aircraft.hp)
	aircraft.hp = hp
	var object: Node2D = scene._ground_objects[1]
	object.visible = true
	_check("sağlam nesne tütmez", not motion.get_smoking_objects().has(object), [])
	object.apply_damage(9999)
	_check("vurulan nesne tüter", motion.get_smoking_objects().has(object), [])
	aircraft.position = base
	aircraft.phase = aircraft.Phase.PARKED
	for i in 100:
		motion.advance(0.05)
	_check("yerde iz silinir", motion.trail.is_empty(), motion.trail.size())


## Tema tüm ekranlara uygulanır; açık ve kapalı düğme ayırt edilir; menü ekranlarında komuta zemini vardır.
func _test_theme(catalog: RefCounted) -> void:
	SceneFlow.go_to_preparation(self, catalog, "three_targets")
	for i in 3:
		await process_frame
	var prep: Control = current_scene
	var start: Button = prep._start_button
	var normal := prep._back_button.get_theme_stylebox("normal") as StyleBoxFlat
	var disabled := prep._back_button.get_theme_stylebox("disabled") as StyleBoxFlat
	_check("tema düğmelere işlenir, kapalı düğme farklı", normal != null and normal.border_color.a > disabled.border_color.a
		and normal.bg_color != disabled.bg_color, [normal, disabled])
	_check("asıl eylem düğmesi vurgulu", (start.get_theme_stylebox("normal") as StyleBoxFlat).bg_color != normal.bg_color, [])
	_check("hazırlıkta komuta zemini", prep.get_children().any(func(c): return c.get_script() == CommandBackground), [])
	var label := Label.new()
	label.theme_type_variation = &"HeaderLabel"
	prep.add_child(label)
	_check("başlıklar vurgu renginde", label.get_theme_color("font_color") == UiTheme.ACCENT, label.get_theme_color("font_color"))


## Arazi: her haritada dağ, orman ve nehir vardır; üs ve pist boştur; aynı seed aynı araziyi verir.
func _test_terrain(catalog: RefCounted) -> void:
	for map_id in ["island_01", "island_02"]:
		var data: Dictionary = catalog.get_map(map_id)
		var view: Node2D = MapView.new()
		view.setup(data)
		var base := Vector2(data["spawn_points"][0]["position"][0], data["spawn_points"][0]["position"][1])
		_check("%s: dağ, orman, nehir var" % map_id, view._ridges.size() >= 2 and view._trees.size() > 200 and view._rivers.size() == 2,
			[view._ridges.size(), view._trees.size(), view._rivers.size()])
		_check("%s: üs çevresinde dağ ve ağaç yok" % map_id,
			view._ridges.all(func(r): return r.all(func(c): return c["top"].distance_to(base) > 190.0)) and view._trees.all(func(t): return t[0].distance_to(base) > 140.0), [])
		_check("%s: nehirler karada doğup denize ulaşır" % map_id, view._rivers.all(func(r):
			return view.is_on_land(r["path"][0]) and not view.is_on_land(r["path"][-1])), view._rivers.map(func(r): return [r["path"][0], r["path"][-1]]))
		var again: Node2D = MapView.new()
		again.setup(data)
		_check("%s: aynı seed aynı arazi" % map_id, again._trees == view._trees and again._rivers == view._rivers, [])
		view.free()
		again.free()


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
