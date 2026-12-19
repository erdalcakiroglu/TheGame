extends SceneTree
## Deneme haritası (docs/HARITA_REHBERI.md): Meis, 5 m/birim, 3072 × 3072 birim. Girit'ten farklı ölçek ve
## boyutta bir paket haritasının aynı kodla yüklendiğini, inceleme sahnesinde ve görevde açıldığını sınar.
## Paket yalnız burada kullanılır (tests/fixtures/content); oyuna kurulmaz.
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")
const RealRange := preload("res://scripts/systems/real_range.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const ROOTS := ["res://tests/fixtures/content"]
var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_trial_map_save.json"
	OptionsService.path = "user://test_trial_map_options.json"
	MissionSave.path = "user://test_trial_map_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog := Catalog.new()
	_check("katalog deneme paketiyle yüklenir", catalog.load_all(Catalog.DEFAULT_PATHS, ROOTS), catalog.errors)
	var map: Dictionary = catalog.get_map("meis")
	_check("harita yüklendi: 5 m/birim, 3072 × 3072", map.get("unit_m") == 5.0 and map.get("world_size") == [3072, 3072], [map.get("unit_m"), map.get("world_size")])
	if map.is_empty():
		_finish()
		return
	_check("Girit kurulu değil, ilk harita Meis", catalog.get_map("girit").is_empty() and catalog.packages.first_map_id() == "meis"
		and catalog.packages.first_mission_id() == "meis_recon", catalog.packages.first_map_id())
	_check("iki hazır bakış ve tek pistli hava alanı", map.get("views", []).size() == 2 and map.get("air_bases", []).size() == 1, map.get("views"))
	var reference: Dictionary = ViewSettings.read()["range_scale"]
	var reach: float = RealRange.converter(map, reference).call(500.0)
	_check("MAM-L 15 km: 5 m/birimde 3000 birim", absf(reach - 3000.0) < 0.1, reach)
	var mission: Dictionary = catalog.get_mission("meis_recon")
	_check("görev yüklendi: serbest uçuş, havada başlar", mission.get("map_id") == "meis" and mission.get("air_start", false), mission.get("map_id"))

	# İnceleme sahnesi: harita kimliği verilir; boyut, bakışlar ve başlık paketten gelir.
	var explorer: Node = load("res://scenes/mission/map_explorer.tscn").instantiate()
	explorer.catalog = catalog
	explorer.map_id = "meis"
	root.add_child(explorer)
	await process_frame
	_check("inceleme sahnesi açıldı: 4 bölge", explorer.regions == 4 and explorer.half == Vector2(1536, 1536), [explorer.regions, explorer.half])
	if explorer.regions == 4:
		_check("bakışlar paketten", explorer.views.size() == 2 and explorer.views[1][4] in ["Pist", "Airstrip"] and explorer.map_name == "Meis", explorer.views)
		# En yüksek nokta (araç çıktısı): harita (3018, 24), 620 m → 124 birim yükseklik.
		var peak: float = explorer.elevation(Vector2(3018, 24) - explorer.half)
		_check("zirve 620 m = 124 birim (yükseklik ölçekle bölünür)", absf(peak - 124.0) < 1.5, peak)
		_check("açık deniz sıfır", explorer.elevation(Vector2(600, 2400) - explorer.half) == 0.0, null)
		var air = explorer.air_bases
		_check("hava alanı kuruldu", air != null and air.sites.has("meis_airfield"), null)
		var runway: Dictionary = map.air_bases[0].runways[0]
		var from := Vector2(runway.from[0], runway.from[1])
		var to := Vector2(runway.to[0], runway.to[1])
		_check("pist 893 m = 178,6 birim", absf(from.distance_to(to) * 5.0 - 893.0) < 1.0, from.distance_to(to))
		var middle := (from + to) / 2.0
		_check("pist karada ve kaplamalı", explorer.elevation(middle - explorer.half) > 0.0 and air.blocks.call(middle - explorer.half), explorer.elevation(middle - explorer.half))
		_check("pistin 60 m yanı kaplamasız (genişlik 30 m, ölçek 5 m/birim)", not air.blocks.call(middle + (to - from).orthogonal().normalized() * 12.0 - explorer.half), null)
		# Bitki kuşakları metreyle seçilir (KURALLAR §118): 620 m'lik haritada 800 m üstü türler ve Girit hurmalıkları yoktur.
		var plants: Dictionary = explorer.nature.counts
		_check("haritada ağaç ve çalı var", int(plants.get("pine", 0)) > 50 and int(plants.get("phrygana", 0)) > 50, plants)
		_check("yüksek kuşak türü yok (dikenli yastık 1800 m üstü)", int(plants.get("cushion", 0)) == 0, plants.get("cushion"))
		_check("Girit hurmalıkları bu haritada yok", not explorer.nature.landmarks.has("vai") and int(plants.get("palm", 0)) == 0, plants.get("palm"))
		explorer.select_view(1)
		_check("pist bakışı pist ortasına odaklanır", explorer.focus.distance_to(middle - explorer.half) < 0.01, explorer.focus)
	explorer.queue_free()
	await process_frame

	# Görev sahnesi aynı haritada açılır.
	SaveService.load_or_create(catalog)
	SceneFlow.start_mission(self, catalog, {}, "clear", "meis_recon", "ac_1")
	var scene: Node = null
	var limit := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < limit:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	_check("3B görev sahnesi açıldı", scene != null and scene.get("world") != null and scene.world.terrain_node != null, null)
	if scene != null and scene.get("world") != null:
		scene.set_process(false)
		_check("görevde harita ölçeği 5 m/birim", scene._unit_m == 5.0, scene._unit_m)
		_check("görevde hava alanı", scene.world.air_bases != null and scene.world.air_bases.sites.has("meis_airfield"), null)
		_check("görevde zirve yüksekliği", absf(scene.world.model.get_surface(Vector2(3018, 24)) - 124.0) < 1.5, scene.world.model.get_surface(Vector2(3018, 24)))
	_finish()


func _check(title: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print(("PASS  " if ok else "FAIL  ") + title + ("" if ok else "  → " + str(detail)))


func _finish() -> void:
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	DirAccess.remove_absolute(OptionsService.path)
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)
