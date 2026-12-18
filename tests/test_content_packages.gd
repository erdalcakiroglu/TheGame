extends SceneTree

const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Packages := preload("res://scripts/data/content_packages.gd")
const Saves := preload("res://scripts/core/mission_save_service.gd")
const Suspended := preload("res://scripts/core/suspended_mission.gd")
var root_dir := "user://package_test_" + str(Time.get_ticks_usec())
var failures := 0
var total := 0


func verify(ok: bool, title: String) -> void:
	total += 1
	if not ok:
		failures += 1
		print("FAIL ", title)


func _json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _fixture(id: String, version: int, dependency := 2) -> String:   # Girit haritası sürüm 2
	var dir := root_dir.path_join(id + "_v" + str(version))
	DirAccess.make_dir_recursive_absolute(dir.path_join("locales"))
	_json(dir.path_join("mission.json"), {"map_id":"girit", "map_version":dependency,
		"mode":"route", "points":[[220,340], [640,920]]})
	var files := {}
	for lang in ["tr","en"]:
		_json(dir.path_join("locales/%s.json" % lang), {"name":lang + " test", "description":"test"})
	for name in ["mission.json","locales/en.json","locales/tr.json"]:
		files[name] = FileAccess.get_sha256(dir.path_join(name))
	_json(dir.path_join("manifest.json"), {"schema":1, "kind":"mission", "id":id, "version":version, "files":files})
	return dir


func _init() -> void:
	await process_frame
	Saves.path = root_dir.path_join("flight.json")
	var core := Catalog.new()
	verify(core.load_all(Catalog.DEFAULT_PATHS, []) and core.get_mission("girit_recon").is_empty() and not core.get_mission("border_watch").is_empty(), "Paket olmadan kariyer")
	var base: String = Packages.roots()[0]
	print("Content root ", base)
	var catalog := Catalog.new()
	verify(catalog.load_all(Catalog.DEFAULT_PATHS, [base]) and catalog.packages.issues.is_empty(), "Paket yüklenir")
	# Bitki kuşağı kuralları (KURALLAR §106): varsayılanlar geçerli, bozuk kural reddedilir.
	var rules: Dictionary = catalog.get_map("girit").vegetation
	verify(Packages.vegetation_valid(rules) and rules.belts.size() == 5 and rules.belts[2].trees.cypress > rules.belts[2].trees.pine, "Bitki kuşakları geçerli")
	var unsorted := rules.duplicate(true)
	unsorted.belts.reverse()
	var unknown := rules.duplicate(true)
	unknown.belts[0].trees["palm"] = 1
	var dense := rules.duplicate(true)
	dense.density = 9
	var palms := rules.duplicate(true)
	palms.palm_groves[0].at = [1]
	verify(not Packages.vegetation_valid(unsorted) and not Packages.vegetation_valid(unknown) and not Packages.vegetation_valid(dense)
		and not Packages.vegetation_valid(palms), "Bozuk bitki kuralı reddedilir")
	verify(rules.palm_groves.size() == 2 and rules.belts[3].shrubs.has("cushion") and rules.tree_line.carob < rules.tree_line.maple,
		"Hurmalık, yastık çalı, keçiboynuzu ve akçaağaç kuralları")
	# Yaz zemini (KURALLAR §107): çimen soluk ve sarıya dönük, kaya açık gri.
	var ground: Dictionary = catalog.get_map("girit").ground
	verify(Packages.ground_valid(ground) and ground.grass.saturation < 0.5 and ground.grass.tint[0] > ground.grass.tint[2]
		and ground.rock.tint[0] > 1.0, "Yaz zemini geçerli")
	var wrong := ground.duplicate(true)
	wrong.grass.tint = [1, 1]
	verify(not Packages.ground_valid(wrong) and not Packages.ground_valid({"lava": {}}) and not Packages.ground_valid([]), "Bozuk zemin kuralı reddedilir")
	var mission := catalog.get_mission("girit_recon")
	if mission.is_empty():
		print("FAIL Girit missing ", catalog.packages.issues)
		quit(1)
		return
	_fixture("test_route", 1)
	_fixture("test_route", 2)
	_fixture("test_route", 3, 99)
	var invalid := _fixture("test_route", 4)
	_json(invalid.path_join("mission.json"), {})
	_fixture("border_watch", 2)
	var paths := [base, root_dir]
	var extra := Catalog.new()
	verify(extra.load_all(Catalog.DEFAULT_PATHS, paths), "Geçersiz paket ana oyunu engellemez")
	verify(extra.packages.issues.size() == 3, "Bozuk özet, uyumsuz harita ve çakışma reddedilir")
	var route := extra.get_mission("test_route")
	verify(route.get("package_version") == 2 and Catalog.objective_count(route) == 2, "Uyumlu en yeni görev")
	verify(extra.get_map("girit").preview != null and route.map_id == "girit", "Ortak arazi ve önizleme")
	for lang in ["tr", "en"]:
		verify(extra.localize(lang) and route.display_name == lang + " test", "Paket dili " + lang)
	var payload := {"setup":{"mission_id":"girit_recon", "content":mission.fingerprint}, "state":{}, "summary":{}}
	# Girit arazisi sürüm 2'de yeniden pişirildi (KURALLAR §107): ilk sürümün kayıt anahtarı artık geçmez.
	verify(mission.fingerprint != Saves.FIRST_GIRIT and mission.package_version == 2
		and catalog.get_map("girit").package_version == 2, "Girit sürüm 2: ilk sürümün kayıt anahtarı geçmez")
	var legacy := {"save_version": Saves.SAVE_VERSION, "catalog_hash": Saves.PRE_PACKAGES,
		"setup": {"mission_id": "girit_recon"}, "state": {}, "summary": {}}
	if Saves.catalog_hash() == Saves.FIRST_CORE:
		_json(Saves.path, legacy)
		verify(Saves.read(extra).status == "ok", "Paket öncesi Girit kaydı açılır")
	verify(Saves.write(payload) and Saves.read(extra).status == "ok", "Yeni görev önceki uçuşu bozmaz")
	verify(Suspended.check(core).status == "content" and not Saves.exists(), "Eksik içerikte kayıt korunur")
	verify(Suspended.check(extra).status == "ok" and Saves.exists(), "Paket geri gelince uçuş açılır")
	payload.setup = {"mission_id":"test_route", "content":route.fingerprint}
	verify(Saves.write(payload) and Saves.read(catalog).status == "content", "Olmayan görev reddedilir")
	_fixture("test_route", 5)
	var updated := Catalog.new()
	verify(updated.load_all(Catalog.DEFAULT_PATHS, paths) and Saves.read(updated).status == "content", "Sürüm değişikliğinde eski uçuş korunur")
	verify(Saves.read(extra).status == "ok", "Uyumlu sürüm okunur")
	Saves.delete()
	var dir := DirAccess.open(root_dir)
	for name in dir.get_directories():
		var path := root_dir.path_join(name)
		for file in ["mission.json","locales/en.json","locales/tr.json","manifest.json"]:
			DirAccess.remove_absolute(path.path_join(file))
		DirAccess.remove_absolute(path.path_join("locales"))
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(root_dir)
	print("%d test, %d başarısız" % [total, failures])
	quit(int(failures > 0))
