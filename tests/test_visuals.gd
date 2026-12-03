extends SceneTree
## Uçak siluetleri ve görsel efekt testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_visuals.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const AircraftShapes := preload("res://scripts/entities/aircraft_shapes.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CommandBackground := preload("res://scripts/ui/command_background.gd")

var _failed := 0
var _total := 0


func _init() -> void:
	SaveService.path = "user://test_save.json"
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
	_check("isabette iz ve patlama noktası", effects.count("tracer") == 1 and effects.count("impact") == 1, effects.effects)
	shot["hit"] = false
	scene._on_attack_effect(shot)
	_check("ıskada hedefin yanında toz", effects.count("miss") == 1 and effects.effects.back()["from"] != target.position, effects.effects.back())
	var before: int = effects.effects.size()
	scene._on_attack_effect({"ok": false, "hit": false, "target_id": target.instance_id})
	_check("reddedilen atışta efekt yok", effects.effects.size() == before, [])

	effects.effects.clear()
	defense.visible = false
	scene._on_defense_effect({"defense_id": defense.instance_id, "hit": true})
	_check("görülmemiş savunma yerini belli etmez", effects.count("tracer") == 0 and effects.count("aircraft_hit") == 1, effects.effects)
	defense.visible = true
	scene._on_defense_effect({"defense_id": defense.instance_id, "hit": false})
	_check("görülen savunmadan iz çıkar", effects.count("tracer") == 1, effects.effects)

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
	await create_timer(float(catalog.settings["ui_settings"]["wreck_delay_seconds"]) + 0.5).timeout
	for i in 3:
		await process_frame
	_check("bekleme sonrası sonuç ekranı", current_scene.name == "ResultsScreen", current_scene.name)

	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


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


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
