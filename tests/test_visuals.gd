extends SceneTree
## Tema, arazi düzeni, onay penceresi, ses zamanlaması ve görev sonu testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_visuals.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const Texts := preload("res://scripts/core/texts.gd")
const MapLayout := preload("res://scripts/view3d/map_layout.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")

var _failed := 0
var _total := 0


func _init() -> void:
	SaveService.path = "user://test_save.json"
	OptionsService.path = "user://test_options.json"
	OptionsService.save_volume_percent(100)
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	load("res://tests/fixed_balance.gd").pin_scenarios(catalog)
	Texts.load_locale("tr")

	await _test_theme(catalog)
	_test_terrain(catalog)
	_test_auto_quality()
	_test_propellers()
	_test_wheel_finish()
	_test_anka3_skin()
	_test_anka3_stores(catalog)
	_test_heat()

	SceneFlow.start_mission(self, catalog, {"light": 3}, "clear", "sample_standard")
	for i in 5:
		await process_frame
	var scene := current_scene
	scene.set_process(false)
	var base: Node3D = scene.world.base
	var night: bool = scene.daytime_id == "night"
	base.set_night(true)
	_check("gece kuleler ve araç farları", base._searchlights.size() == 4
		and base._headlights.size() == 2 + base.engines.size()
		and (base._searchlights + base._headlights).all(func(l): return l.visible), [])
	var start_basis: Basis = base._searchlights[0].basis
	base.update_service(3.0)
	_check("projektör görev saatiyle tarar", not start_basis.is_equal_approx(base._searchlights[0].basis), [])
	base.update_service(0.0)
	_check("gece hangar tabelaları ve tavan ışıkları", base._hangar_signs.size() == 3
		and base._hangar_signs.all(func(s): return not s.shaded)
		and base._hangar_lights.size() == 4 and base._hangar_lights.all(func(l): return l.light_energy == 6.0), [])
	_check("pist ışık izleri tek grupta", base._spill.visible and base._spill.multimesh.instance_count > 50, [])
	base.set_wet(true)
	_check("ıslak zeminde ışık izi", base._spill_material.get_shader_parameter("wet") == 1.0, [])
	base.set_wet(false)
	_check("kuru zeminde ışık izi", base._spill_material.get_shader_parameter("wet") == 0.0, [])
	_check("gece pist parıltısı ve bina ışıkları", base._halos.visible and base._halos.multimesh.instance_count > 0
		and not base._windows.is_empty() and base._windows.all(func(p): return p.material_overlay != null), base._halos.multimesh.instance_count)
	_check("gece apron ve pist ışıkları", base._apron_lights.size() == 3 and base._apron_lights.all(func(l): return l.visible)
		and base._lenses.get_shader_parameter("intensity") > 1.0, base._lenses)
	base.set_night(false)
	_check("gündüz projektör ve farlar kapalı", (base._searchlights + base._headlights).all(func(l): return not l.visible), [])
	_check("gündüz hangar ve pist aydınlatması sıfırlanır", not base._spill.visible
		and base._hangar_signs.all(func(s): return s.shaded)
		and base._hangar_lights.all(func(l): return l.light_energy == 4.0), [])
	_check("gündüz pist parıltısı ve bina ışıkları kapanır", not base._halos.visible and base._windows.all(func(p): return p.material_overlay == null), null)
	_check("gündüz apron projektörleri ve ek parlaklık kapanır", base._apron_lights.all(func(l): return not l.visible)
		and base._lenses.get_shader_parameter("intensity") == 1.0, null)
	base.set_night(night)
	var vegetation: Node3D = scene.world.vegetation
	_check("kıyıda kayalıklar oluşur", scene.world.sea.shore_rocks > 0, scene.world.sea.shore_rocks)
	_check("ağaçların uzak modeli var", not vegetation._tree_chunks.is_empty(), vegetation._tree_chunks.size())
	if not vegetation._tree_chunks.is_empty():
		var chunk = vegetation._tree_chunks[0]
		var count: int = chunk.multi.instance_count
		vegetation.update_lod(chunk.center + Vector3.RIGHT * 1700.0)
		_check("uzak ağaçlar sadeleşir", chunk.multi.mesh == chunk.distant and chunk.multi.instance_count == count, count)
		vegetation.update_lod(chunk.center + Vector3.RIGHT * 1250.0)
		_check("geçiş sınırında model değişmez", chunk.multi.mesh == chunk.distant, null)
		vegetation.update_lod(chunk.center)
		_check("yakın ağaçlar ayrıntılıdır", chunk.multi.mesh == chunk.detailed, null)
	base.set_wet(true)
	var wet: float = base._pavement.roughness
	base.set_wet(false)
	_check("ıslak pist daha parlak", wet < base._pavement.roughness, wet)
	var effects: Node3D = scene.effects_3d
	effects.set_process(false)
	scene._cues.set_process(false)
	var aircraft: Node2D = scene._aircraft
	var defense: Node2D = scene._air_defenses[0]

	scene._on_defense_effect({"defense_id": defense.instance_id, "hit": true})
	_check("görülmemiş savunma yerini belli etmez", not defense.visible and effects.munitions_in_flight() == 0,
		effects.munitions_in_flight())
	defense.visible = true
	scene._on_defense_effect({"defense_id": defense.instance_id, "hit": false})
	_check("görülen savunmadan mühimmat çıkar", effects.munitions_in_flight() == 1, effects.munitions_in_flight())
	effects.advance(5.0)
	scene._on_attack_effect({"ok": false, "hit": false, "target_id": scene._ground_objects[0].instance_id})
	_check("reddedilen atışta mühimmat çizilmez", effects.munitions_in_flight() == 0, effects.munitions_in_flight())

	await _test_window_and_dialog(scene)
	_test_sound_timing(scene)
	_test_base_raid(scene, catalog)
	_test_structure_fire()
	_test_camp_response(scene)

	# Uçak düşünce sonuç ekranı kısa süre bekler, enkaz patlaması görülür.
	aircraft.apply_damage(9999)
	scene._controller.check()
	for i in 3:
		await process_frame
	_check("düşüşte sahne hemen değişmez, bekleyen işler duraklamaz", current_scene == scene and scene._cues.run_while_paused
		and effects.run_while_paused, current_scene.name)
	var ended_at: float = scene._clock.elapsed
	scene._clock.set_speed(5.0)
	scene._process(0.5)
	_check("görev bitince zaman düğmesi oyunu ilerletmez", scene._clock.elapsed == ended_at, [ended_at, scene._clock.elapsed])
	await create_timer(float(catalog.settings["ui_settings"]["wreck_delay_seconds"]) + 0.5).timeout
	for i in 3:
		await process_frame
	_check("bekleme sonrası sonuç ekranı", current_scene.name == "DebriefingScreen", current_scene.name)
	await _test_basin_final(catalog)
	current_scene.queue_free()
	await create_timer(0.15).timeout

	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _test_camp_response(scene: Node) -> void:
	var view: Node3D = scene.target_views["depot_01"]
	var team: Node3D = view.response
	var guards: Node3D = view.soldiers
	_check("depo çevresinde müdahale aracı ve siperler var", team.engine != null
		and team.vehicles.size() >= 2 and not guards.cover_slots.is_empty(), team.vehicles.size())
	if team.engine == null:
		return
	var home: Vector3 = team.engine.position
	var hp: int = view.target.hp
	var was_visible := view.visible
	view.visible = true
	var sounds := []
	var record := func(id): sounds.append(id)
	scene._sfx.played.connect(record)
	view.raise_alarm()
	scene._sound_alarm(view)
	scene._sfx.played.disconnect(record)
	view.visible = was_visible
	_check("aynı anda tek tesis sireni çalar", sounds == ["siren"], sounds)
	team.update(2.0)
	var positions: Array = team.vehicles.map(func(v): return v.node.position)
	team.update(0.0)
	_check("yakındaki patlamada araçlar dağılır, itfaiye bekler", home == team.engine.position
		and team.vehicles.any(func(v): return v.node.position.distance_to(team._ground(v.home)) > 2.0), positions)
	_check("duraklamada kamp donuyor", positions == team.vehicles.map(func(v): return v.node.position), [])
	guards.update(10.0)
	var used := {}
	for soldier in guards._soldiers:
		if soldier.goal in guards.cover_slots:
			used[soldier.goal] = true
	_check("ulaşılabilir siperler tek kişilik ve askerler yere yatar", guards.sheltered > 0
		and guards.sheltered == used.size() and guards.prone_count() == guards.count(), used.size())
	view.show_damage(3, 15)
	team.update(7.0)
	_check("hasar alan tesise su püskürtülür", team.engine.water.visible and team.engine.position.distance_to(home) > 25, [])
	view.raise_alarm()
	team.update(14.0)
	_check("araç geri döner, görsel müdahale hedef canını değiştirmez", not team.engine.water.visible
		and team.engine.position.is_equal_approx(home) and view.target.hp == hp, team.engine.position)


func _test_structure_fire() -> void:
	var fx := preload("res://scripts/view3d/effects_3d.gd").new()
	root.add_child(fx)
	fx.setup(null, 83)
	fx.night = true
	fx._flash(Vector3.ZERO, 40, 5)
	fx.advance(0.5)
	_check("gece patlama ışığı sürer", fx._lights.size() == 1 and fx._lights[0].node.light_energy > 0, [])
	fx.advance(0.4)
	_check("gece patlama ışığı söner", fx._lights.is_empty(), [])
	fx.night = false
	fx.set_smoke("depot", Vector3.ZERO, 2)
	fx.advance(0.1)
	var source: Dictionary = fx._smokes.depot
	_check("yangında alevler, ışık ve közler belirir", source.flames.size() == 4
		and source.light.light_energy > 0.0 and fx.count("spark") > 0, source)
	for i in 125:
		fx.set_smoke("depot", Vector3.RIGHT, 2)
		fx.advance(0.1)
	_check("konum güncellemesi yangını uzatmaz, yalnız duman kalır", source.flames.is_empty()
		and source.light == null and fx.count("smoke") > 0, source)
	for i in 320:
		fx.advance(0.1)
	_check("soğuyan yapıda duman dağılır", fx.count("smoke") == 0, fx.count("smoke"))
	fx.set_smoke("other", Vector3.ZERO, 2)
	fx.restore_burn_ages({"other": fx.burn_ages().depot})
	fx.advance(0.1)
	_check("kayıttaki sönmüş yangın tekrar başlamaz", fx._smokes.other.flames.is_empty() and fx.count("smoke") == 0, [])
	fx.set_smoke("depot", Vector3.ZERO, 3)
	fx.advance(0.1)
	_check("hasar arttığında yangın yeniden başlar", source.flames.size() == 5, source)
	var bursts := []
	fx.blasted.connect(func(_at, power): bursts.append(power))
	fx.depot_blast("depot")
	for step in 25:
		fx.advance(0.1)
	_check("depoda üç ikincil patlama olur", bursts.size() == 3, bursts)
	fx.free()


func _test_basin_final(catalog: RefCounted) -> void:
	SceneFlow.start_mission(self, catalog, {"light": 24}, "fog", "basin_final")
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.get("_base_raid") != null:
			break
	var scene := current_scene
	_check("Four Horizons açılır", scene != null and scene.get("_base_raid") != null, scene)
	if scene == null or scene.get("_base_raid") == null:
		return
	scene.set_process(false)
	var raid: RefCounted = scene._base_raid
	var events := []
	raid.auto_reloaded.connect(func(): events.append("reload"))
	raid.intercepted.connect(func(i): events.append(i))
	raid.hit.connect(func(hp): events.append(hp))
	for second in range(1, 121):
		scene._clock.elapsed = second + 0.03
		scene._advance(1.0)
		if second == 29:
			_check("ilk dalgada dört füze biter, erken ikmal açık", raid.ammo == 0 and scene._resupply_button.visible, raid.ammo)
		if second == 90:
			_check("ikinci alarmdan önce otomatik ikmal", raid.ammo == 4 and not scene._resupply_button.visible, raid.ammo)
	_check("sekiz İHA önlenir, üs ve görev korunur", scene._controller.base_hp == 100
		and scene._controller.status == scene._controller.Status.RUNNING and events == [0, 1, 2, 3, "reload", 4, 5, 6, 7], events)


func _test_base_raid(scene: Node, catalog: RefCounted) -> void:
	var raid := preload("res://scripts/view3d/base_raid.gd").new()
	var base: Node3D = scene.world.base
	var events := []
	_check("örnek görevde üs saldırısı yok", scene._base_raid == null, [])
	var count := int(catalog.get_mission("basin_final").get("base_raid", 0))
	_check("final saldırıları kademeli", catalog.get_mission("border_final").get("base_raid") == 2
		and catalog.get_mission("harbor_final").get("base_raid") == 3 and count == 4, count)
	if count != 4:
		return
	raid.setup(base, scene.effects_3d, count, 0.0)
	raid.alert.connect(func(n): events.append("alert%d" % n))
	raid.intercepted.connect(func(i): events.append(i))
	raid.cleared.connect(func(n): events.append("clear%d" % n))
	var parked: Transform3D = base.battery_missiles[0].transform
	raid.update(15.5)
	var flying: Transform3D = base.battery_missiles[0].transform
	_check("alarm ve ilk füze", events == ["alert4"] and parked != flying and raid.drones[0].visible, events)
	raid.update(15.5)
	_check("duraklamada füze sabit", base.battery_missiles[0].transform == flying, [])
	raid.update(30.0)
	raid.update(31.0)
	_check("her önleme yalnız bir kez işlenir", events == ["alert4", 0, 1, 2, 3, "clear4"]
		and raid.drones.all(func(d): return not d.visible) and base.battery_missiles.all(func(m): return not m.visible), events)
	raid.update(15.5)
	_check("görev saatinden uçuş konumu geri kurulur", base.battery_missiles[0].transform == flying
		and base.battery_missiles[0].visible and events.size() == 6, events)
	raid.update(31.0)
	_check("ilk dalgada dört füze harcanır", raid.ammo == 0 and raid.can_resupply(31.0), raid.ammo)
	raid.update(108.0)
	_check("ikmalsiz ikinci dalga üs hasarı verir", raid.hp == 75 and not raid.resupply(108.0)
		and scene.effects_3d.smoke_level("base_raid_0") == 2, raid.hp)
	raid.update(120.0)
	_check("dört isabet üssü devre dışı bırakır", raid.hp == 0 and raid.ammo == 0, raid.hp)
	var controller := preload("res://scripts/systems/mission_controller.gd").new(scene._aircraft, [], scene._clock,
		{"time_limit_seconds": 0, "objective": "strike"}, catalog.settings.scoring, {}, {})
	var results := []
	controller.finished.connect(func(r): results.append(r))
	controller.base_hp = raid.hp
	controller.check()
	_check("üs kaybı görevi bitirir", results.size() == 1 and results[0].reason == "base_lost" and results[0].score == 0, results)
	raid.update(40.0)
	_check("tek ikmal hakkı tüm rayları doldurur", raid.resupply(40.0) and not raid.resupply(40.0)
		and raid.ammo == 4 and base.battery_missiles.all(func(m): return m.visible), raid.ammo)
	raid.update(120.0)
	_check("ikmalle ikinci dalga önlenir", raid.hp == 100 and raid.ammo == 0, raid.hp)
	for health in [100, 50]:
		var scoring := preload("res://scripts/systems/mission_controller.gd").new(scene._aircraft, [], scene._clock,
			{"time_limit_seconds": 0, "objective": "strike"}, catalog.settings.scoring, {}, {})
		scoring.base_hp = health
		scoring.finished.connect(func(r): results.append(r))
		scoring._finish(true, "objectives_done")
	_check("iki isabet başarı puanını yüzde on düşürür", results[1].score > 0
		and results[2].score == results[1].score - roundi(results[1].score * 0.1), results)
	for restored in [false, true]:
		var fresh := preload("res://scripts/view3d/base_model.gd").new()
		root.add_child(fresh)
		fresh.build(360.0, 0.0, {})
		var resumed := preload("res://scripts/view3d/base_raid.gd").new()
		resumed.setup(fresh, scene.effects_3d, 3, 120.0, restored)
		_check("liman finalinde ikmal kararı kayıttan geri gelir", resumed.hp == (100 if restored else 50)
			and resumed.ammo == (1 if restored else 0), [restored, resumed.hp, resumed.ammo])
		if restored:
			_check("ikmal yapılmışsa yapılar sağlam ve itfaiye beklemede", not resumed.hangar_damaged
				and fresh._rubble.all(func(n): return not n.visible) and not fresh.engines[0].water.visible, [])
		else:
			_check("kayıt yüklenince hasar ve su akışı geri gelir", resumed.hangar_damaged
				and fresh.engines[0].water.visible and fresh._rubble[1].visible and fresh._rubble[2].visible, [])
			resumed.update(122.0)
			_check("iki araç ayrı yollardan müdahale eder", fresh.engines[1].water.visible
				and fresh.engines[0].position.x < -55 and fresh.engines[1].position.x > 136, [])
			resumed.update(155.0)
			_check("yangından sonra enkaz ve onarım ekibi kalır", fresh.repair_crew[2].visible
				and fresh._rubble[2].visible and not fresh.engines[1].water.visible, [])
			resumed.update(180.0)
			_check("onarım bitince hangar çalışır, isabetler puanda kalır", not resumed.hangar_damaged
				and resumed.hp == 50 and not fresh.repair_crew[2].visible and not fresh._rubble[2].visible, [])
		fresh.free()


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
	var cues: Node = scene._cues
	cues.advance(10.0)
	var heard: Array = []
	var listener := func(id: String): heard.append(id)
	scene._sfx.played.connect(listener)
	scene._sfx.muted = false
	var target: Node2D = scene._ground_objects[0]
	var result := {"ok": true, "hit": true, "reason": "", "munition_id": "light", "target_id": target.instance_id,
		"target_name": target.display_name, "damage": 1, "hit_chance": 85.0, "roll": 1.0, "target_hp": target.hp,
		"target_max_hp": target.max_hp, "target_disabled": false, "distance": 100, "range": 180, "flight_seconds": 1.0, "guidance": "laser"}
	scene._combat.attack_launched.emit(result)
	_check("atış anında yalnızca fırlatma sesi", heard == ["launch"], heard)
	heard.clear()
	scene._combat.attack_resolved.emit(result)
	_check("varışta isabet sesi", heard == ["hit"], heard)
	heard.clear()
	var other: Node2D = scene._ground_objects[2]
	other.apply_damage(9999)
	_check("hedef yıkılınca patlama sesi", heard == ["explosion"], heard)
	scene._sfx.played.disconnect(listener)


## Ekranlar arayüz kiti temasını kullanır; açık ve kapalı düğme ayırt edilir; asıl eylem vurguludur.
func _test_theme(catalog: RefCounted) -> void:
	SceneFlow.go_to_preparation(self, catalog, "sample_standard")
	for i in 3:
		await process_frame
	var prep: Control = current_scene
	var start: Button = prep.start_button
	var normal := prep.back_button.get_theme_stylebox("normal") as StyleBoxFlat
	var disabled := prep.back_button.get_theme_stylebox("disabled") as StyleBoxFlat
	_check("tema düğmelere işlenir, kapalı düğme farklı", normal != null and disabled != null
		and (normal.bg_color != disabled.bg_color or normal.border_color != disabled.border_color),
		[normal.bg_color, disabled.bg_color, normal.border_color, disabled.border_color] if normal != null and disabled != null else null)
	_check("asıl eylem düğmesi vurgulu", (start.get_theme_stylebox("normal") as StyleBoxFlat).bg_color != normal.bg_color, [])
	_check("ekran kökünde arayüz kiti teması", prep.theme == UiThemeV2.get_theme(), prep.theme)


## Arazi: her haritada dağ, orman ve nehir vardır; üs ve pist boştur; aynı seed aynı araziyi verir.
func _test_terrain(catalog: RefCounted) -> void:
	for map_id in ["island_01", "border_01"]:
		var data: Dictionary = catalog.get_map(map_id)
		var view: RefCounted = MapLayout.new()
		view.setup(data)
		var base := Vector2(data["spawn_points"][0]["position"][0], data["spawn_points"][0]["position"][1])
		_check("%s: dağ, orman, nehir var" % map_id, view._ridges.size() >= 2 and view._trees.size() > 200 and view._rivers.size() == data["visual"]["rivers"].size() and not view._rivers.is_empty(),
			[view._ridges.size(), view._trees.size(), view._rivers.size()])
		_check("%s: üs çevresinde dağ ve ağaç yok" % map_id,
			view._ridges.all(func(r): return r.all(func(c): return c["top"].distance_to(base) > 190.0)) and view._trees.all(func(t): return t[0].distance_to(base) > 140.0), [])
		if map_id == "island_01":
			_check("%s: nehirler karada doğup denize ulaşır" % map_id, view._rivers.all(func(r):
				return view.is_on_land(r["path"][0]) and not view.is_on_land(r["path"][-1])), view._rivers.map(func(r): return [r["path"][0], r["path"][-1]]))
		var again: RefCounted = MapLayout.new()
		again.setup(data)
		_check("%s: aynı seed aynı arazi" % map_id, again._trees == view._trees and again._rivers == view._rivers, [])


func _test_anka3_skin() -> void:
	const Aircraft := preload("res://scripts/view3d/aircraft/catalog.gd")
	const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
	var body := Aircraft.build("uav_anka3", "TUSAŞ ANKA-3")
	var shell := body.get_node("Model/Body") as MeshInstance3D
	var title := body.get_node("Lettering") as Label3D
	var faces := shell.mesh.get_faces()
	var surface := Kit._surface_point(faces, title.position, Vector3.UP)
	var clearance := title.position.y - surface.y
	_check("ANKA-3 sabit gövde iki kanadı kapsar, yazı kanada oturur",
		is_equal_approx(shell.get_aabb().size.x, 13.1) and clearance > 0.0 and clearance < 0.04, clearance)
	var duct := body.get_node("Model/IntakeDuct") as MeshInstance3D
	var arrays := duct.mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var facing := 0
	for i in vertices.size():
		if vertices[i].z > -2.2 and normals[i].dot(Vector3.FORWARD) > 0.9:
			facing += 1
	_check("ANKA-3 hava kanalı arka duvarı önden görünür", facing >= 3, facing)
	var nozzle := body.get_node("Model/Nozzle") as MeshInstance3D
	var exhaust := body.get_node("Exhaust") as Node3D
	_check("ANKA-3 egzoz ışığı lülenin içinde", nozzle.get_aabb().has_point(exhaust.position), exhaust.position)
	for side in ["L", "R"]:
		var strobe := body.get_node("Model/Strobe" + side) as Node3D
		var nav := body.get_node("NavHalo" + side) as Node3D
		var gap := strobe.position.y - Kit._surface_point(faces, strobe.position, Vector3.UP).y
		_check("ANKA-3 çakar ve seyir ışığı kanat ucunda " + side,
			absf(strobe.position.x) > 6.4 and gap > 0.0 and gap < 0.04
			and nav.position.distance_to(strobe.position) < 0.35, gap)
		var pivot := body.get_node("Gear/MainLeg" + side + "Fold") as Node3D
		var linked := ["Scissor", "BrakeLine", "Oleo"].all(func(piece):
			return pivot.has_node(piece + side))
		_check("ANKA-3 makas, hortum ve amortisör ana bacakla toplanır " + side, linked, pivot.name)
	body.free()


func _test_anka3_stores(catalog: RefCounted) -> void:
	var cfg := preload("res://scripts/view3d/view_settings.gd").read()
	var stage := preload("res://scripts/view3d/aircraft_stage.gd").new()
	root.add_child(stage)
	stage.build(false, false)
	stage.show_aircraft("uav_anka3", "ANKA-3", 1.0)
	# Hangar örnek yükü katalog sırasındadır. SOM-J listenin sonunda da görünmeli.
	stage.show_stores(["teber", "teber", "tolun", "tolun", "somj", "somj"], cfg.store_scale, cfg.store_shape)
	_check("ANKA-3 hangar önizlemesinde iki SOM-J", stage.get_shown_shapes() == ["som", "som"], stage.get_shown_shapes())
	stage.show_stores(["tolun", "somj"], cfg.store_scale, cfg.store_shape)
	_check("ANKA-3 hazırlıkta tek SOM-J ve tek pilon", stage.get_shown_shapes() == ["som"]
		and stage.model.get_node("StationL").visible and not stage.model.get_node("StationR").visible, stage.get_shown_shapes())
	stage.show_stores(["somj", "somj"], cfg.store_scale, cfg.store_shape)
	_check("ANKA-3 hazırlıkta yalnız SOM-J varsa iki kanat da temiz", stage.get_shown_shapes().is_empty()
		and not stage.model.get_node("StationL").visible and not stage.model.get_node("StationR").visible, stage.get_shown_shapes())
	stage.free()

	var plane := preload("res://scripts/entities/aircraft.gd").new()
	var view := preload("res://scripts/view3d/aircraft_view.gd").new()
	var data: Dictionary = catalog.get_aircraft("uav_anka3")
	var base := float(data.game_stats.radar_signature)
	var extra := float(data.game_stats.external_somj_signature)
	plane.setup(data, Vector2.ZERO, Vector2(500, 500))
	plane.set_loadout({"somj": 2, "tolun": 1})
	view.setup(plane, "uav_anka3", "ANKA-3", 2.0, cfg.store_scale, cfg.store_shape)
	var body := view.get_node("Body") as Node3D
	var left := body.get_node("StationL") as Node3D
	var right := body.get_node("StationR") as Node3D
	_check("ANKA-3 iki füze simetrik", view.get_shown_stores() == ["somj", "somj"]
		and left.position.x < 0 and left.position.is_equal_approx(right.position.bounce(Vector3.RIGHT)), left.position)
	for mount in [right, left]:
		plane.consume_ammo("somj")
		var from := view.get_release_point()
		var expected: Vector3 = view.transform * (body.transform * mount.position)
		_check("ANKA-3 füze doğru askıdan ayrılır ve pilon kalır " + str(mount.name), from.is_equal_approx(expected)
			and mount.visible and not mount.get_node("Store").visible
			and view.get_shown_stores().size() == plane.get_ammo("somj"), [from, expected, view.get_shown_stores()])
	plane.consume_ammo("tolun")
	_check("ANKA-3 TOLUN boş askıya taşınmaz", view.get_release_point().is_equal_approx(view.position + Vector3.DOWN * 3)
		and view.get_shown_stores().is_empty(), view.get_shown_stores())
	plane.set_loadout({"somj": 2, "tolun": 1})
	_check("ANKA-3 ikmalde iki füze geri gelir", view.get_shown_shapes() == ["som", "som"], view.get_shown_shapes())
	plane.consume_ammo("tolun")
	var saved := plane.to_save()
	plane.set_loadout({"somj": 1})
	plane.from_save(saved)
	_check("ANKA-3 TOLUN bitince ve kayıt yüklenince SOM-J dışarıda kalır",
		view.get_shown_stores().size() == 2 and is_equal_approx(plane.radar_signature, base + 2 * extra), plane.radar_signature)
	plane.consume_ammo("somj")
	_check("ANKA-3 dış atışta kapak açılmaz, radar izi bir kademe düşer",
		view.begin_bay_release("somj", 3.0).is_empty() and is_equal_approx(plane.radar_signature, base + extra), plane.radar_signature)
	plane.consume_ammo("somj")
	_check("ANKA-3 boş pilonlar temel radar izini korur", is_equal_approx(plane.radar_signature, base), plane.radar_signature)
	plane.set_loadout({"somj": 2, "tolun": 0})
	_check("ANKA-3 iki iç SOM-J temel radar izini korur", view.get_shown_stores().is_empty()
		and is_equal_approx(plane.radar_signature, base), plane.radar_signature)
	root.add_child(view)
	for side in ["R", "L"]:
		plane.consume_ammo("somj")
		var door: Node3D = body.get_node("Model/BayHatch" + side + "Pivot")
		var store: Node3D = body.get_node("Model/BayStore" + side)
		var release := view.begin_bay_release("somj", 3.0)
		var fx := preload("res://scripts/view3d/effects_3d.gd").new()
		root.add_child(fx)
		fx.launch(Vector3.ZERO, Vector3(0, 0, -20), 3.0, func(): pass, Callable(), true, 0.0, "som", release)
		var flight: Dictionary = fx._munitions[0]
		view.update(20, 0.4)
		fx.advance_game(0.4)
		var opened := door.basis
		view.update(20, 0.0)
		_check("ANKA-3 iç kapak açılır, duraklatmada donarken tek model görünür " + side,
			not opened.is_equal_approx(Basis.IDENTITY) and door.basis == opened and store.visible and not flight.node.visible, opened)
		plane.position += Vector2(10, 0)
		view.update(20, 0.35)
		fx.advance_game(0.35)
		_check("ANKA-3 hareketli hazneden ayrılınca uçuş modeli devralır " + side,
			not store.visible and flight.node.visible and flight.from.is_equal_approx(release.point.global_position)
			and release.point.name == "BayExit" + side, flight.from)
		view.update(20, 0.6)
		fx.advance_game(2.25)
		_check("ANKA-3 kapak kapanır ve atış süresi korunur " + side,
			door.basis.is_equal_approx(Basis.IDENTITY) and fx._munitions.is_empty(), door.basis)
		fx.free()
	plane.set_loadout({"teber": 1})
	_check("ANKA-3 dış yük yoksa pilonlar görünmez", not left.visible and not right.visible
		and view.get_shown_stores().is_empty(), view.get_shown_stores())
	view.free()
	plane.free()


func _test_wheel_finish() -> void:
	const Aircraft := preload("res://scripts/view3d/aircraft/catalog.gd")
	const Finish := preload("res://scripts/view3d/aircraft/wheel.gdshader")
	var counts := {"uav_anka3": 4, "uav_global_hawk": 5, "uav_valkyrie": 0}
	for id in Aircraft.BUILDERS:
		var body := Aircraft.build(id, "")
		var wheels: Array = body.get_meta("wheels", [])
		_check(id + " tekerlek sayısı", wheels.size() == counts.get(id, 3), wheels.size())
		for wheel in wheels:
			var pivot: Node3D = wheel.pivot
			var valid := true
			pivot.rotate_x(0.7)
			for suffix in ["Tire", "Hub"]:
				var part := pivot.find_child("*" + suffix, true, false) as MeshInstance3D
				if part == null:
					valid = false
					continue
				var mat := part.material_override as ShaderMaterial
				valid = valid and mat != null and mat.shader == Finish and mat.get_shader_parameter("rubber") == (suffix == "Tire")
				var center := pivot.transform * (part.transform * part.get_aabb().get_center())
				valid = valid and center.distance_to(pivot.position) < wheel.radius * 0.02
			_check(id + " dönen lastik ve jant", valid, pivot.name)
		body.free()


func _test_heat() -> void:
	const Aircraft := preload("res://scripts/view3d/aircraft/catalog.gd")
	const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
	const BASIC := preload("res://scripts/view3d/aircraft/heat.gdshader")
	const HIGH := preload("res://scripts/view3d/aircraft/heat_refraction.gdshader")
	for id in ["uav_anka3", "uav_kizilelma", "uav_global_hawk", "uav_valkyrie"]:
		var body := Aircraft.build(id, "")
		var exhaust := body.get_node("Exhaust") as Node3D
		var gas := exhaust.get_node("Heat") as MeshInstance3D
		var mat := gas.material_override as ShaderMaterial
		_check(id + " park halinde egzoz kapalı", not exhaust.visible, exhaust.visible)
		for high in [false, true, false]:
			Kit.set_heat_quality(exhaust, high)
			_check(id + " gaz izi kalitesi", mat.shader == (HIGH if high else BASIC)
				and mat.get_shader_parameter("extent") == gas.get_aabb().size, high)
		body.free()


func _test_propellers() -> void:
	const Aircraft := preload("res://scripts/view3d/aircraft/catalog.gd")
	const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
	for id in ["uav_tb2", "uav_anka", "uav_akinci", "uav_aksungur", "uav_mq9b", "uav_wing_loong2"]:
		var body := Aircraft.build(id, "")
		var props := body.find_children("Propeller*", "Node3D", false, false)
		var expected := 2 if id in ["uav_akinci", "uav_aksungur"] else 1
		_check(id + " pervane sayısı", props.size() == expected, props.size())
		for prop in props:
			var arms := prop.get_node("Blades")
			var blur := prop.get_node("Blur") as MeshInstance3D
			var count = blur.material_override.get_shader_parameter("blades")
			_check(id + " hangarda net paller", arms.visible and not blur.visible, prop.name)
			Kit.set_spinning(prop, true)
			_check(id + " uçuşta pal izleri", not arms.visible and blur.visible and count == arms.get_child_count(), count)
			Kit.set_spinning(prop, false)
			_check(id + " inişte net paller", arms.visible and not blur.visible, prop.name)
		body.free()


func _test_auto_quality() -> void:
	var profile := preload("res://scripts/view3d/quality.gd").new()
	profile.select("auto")
	for frame in 300:
		profile.sample(1.0 / 60.0)
	profile.sample(2.0)
	_check("60 FPS ve tek duraklama kaliteyi değiştirmez", profile.active == "medium", profile.active)
	for frame in 160:
		profile.sample(1.0 / 30.0)
	_check("sürekli düşük kare hızında bir kademe iner", profile.active == "low", profile.active)
	for frame in 1200:
		profile.sample(1.0 / 120.0)
	_check("düşüşten hemen sonra geri yükselmez", profile.active == "low", profile.active)
	profile.select("auto")
	for frame in 920:
		profile.sample(0.01)
	_check("uzun süre hızlı çizimde yükselir", profile.active == "high", profile.active)
	for frame in 1250:
		profile.sample(1.0 / 120.0)
	_check("yeterli hızda Ultra seçilebilir", profile.active == "ultra", profile.active)
	profile.select("high")
	for frame in 320:
		profile.sample(0.05)
	_check("elle seçim sabit kalır", profile.active == "high" and not profile.automatic, profile.active)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
