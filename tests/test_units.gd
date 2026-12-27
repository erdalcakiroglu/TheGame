extends SceneTree
## Ortak araç yapısı (KURALLAR §206): araç kaydı (data/units.json) ve görev dosyasındaki tek `units` listesi.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Packages := preload("res://scripts/data/content_packages.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	var types: Dictionary = Packages.unit_types()
	_check("araç kaydı okunur: dört aile de var", types.size() >= 20
		and ["defense", "field", "target", "ship"].all(func(f): return types.values().any(func(t): return t.family == f)), types.size())
	# Her araç tipi var olan bir katalog kaydına bağlıdır.
	var broken: Array = []
	for type: Dictionary in types.values():
		var ok := true
		match type.family:
			"defense":
				ok = not catalog.get_air_defense(str(type.defense_id)).is_empty()
			"field":
				ok = type.kind in Packages.SCENERY_KINDS and not catalog.get_ground_target(str(type.target_id)).is_empty() \
					and (not type.has("tank") or type.tank in Packages.TANK_TYPES)
			"target":
				ok = not catalog.get_ground_target(str(type.target_id)).is_empty()
			"ship":
				ok = not catalog.get_ground_target(str(type.target_id)).is_empty() and type["class"] in ["carrier", "frigate", "corvette", "submarine"] \
					and float(type.speed) > 0.0
		if not ok:
			broken.append(type.id)
	_check("her araç tipi geçerli bir katalog kaydına bağlı", broken.is_empty(), broken)
	var land: Array = catalog._air_defense.values().filter(func(d): return d["visual"].has("size_m")).map(func(d): return d["id"])
	_check("kara savunmalarının hepsi kayıtta", land.all(func(id): return types.has(id)), land)

	# Bir satır, ailesine göre doğru listeye açılır.
	var spec := {"map_id": "girit", "units": [
		{"id": "sam", "unit": "s300", "position": [8330, 2720]},
		{"id": "tanks", "unit": "tank_abrams", "position": [9800, 5330], "facing_deg": 350},
		{"id": "depot", "unit": "mountain_depot", "position": [10210, 6260], "facing_deg": 30},
		{"id": "fleet", "unit": "frigate", "route": [[1500, 2600], [2100, 3200], [900, 3200]]}]}
	var out: Dictionary = Packages.expand_units(spec)
	_check("savunma satırı defenses listesine açılır", out.get("defenses") == [{"id": "sam", "position": [8330, 2720], "defense_id": "s300"}], out.get("defenses"))
	_check("kara birliği scenery listesine açılır; tank tipi ve hedef kimliği kayıttan gelir", out.get("scenery") == [{"id": "tanks",
		"position": [9800, 5330], "facing_deg": 350, "kind": "tank_battery", "target_id": "tank", "tank": "abrams"}], out.get("scenery"))
	_check("genel hedef field_targets listesine açılır", out.get("field_targets") == [{"id": "depot", "position": [10210, 6260], "facing_deg": 30,
		"target_id": "mountain_depot"}], out.get("field_targets"))
	_check("gemi ships listesine açılır; sınıf ve hız kayıttan gelir", out.get("ships") == [{"id": "fleet",
		"route": [[1500, 2600], [2100, 3200], [900, 3200]], "target_id": "escort_frigate", "class": "frigate", "speed": 8.0}]
		and not out.has("units"), out.get("ships"))
	_check("units yoksa görev olduğu gibi kalır", Packages.expand_units({"map_id": "girit", "targets": []}) == {"map_id": "girit", "targets": []}, [])
	_check("bilinmeyen araç tipi ve aileye yabancı alan reddedilir",
		Packages.expand_units({"units": [{"id": "x", "unit": "ufo", "position": [1, 1]}]}) == null
		and Packages.expand_units({"units": [{"id": "x", "unit": "s300", "position": [1, 1], "route": []}]}) == null, [])
	_check("eski liste ile yeni liste birleşir", Packages.expand_units({"defenses": [{"id": "a", "defense_id": "tor_m1", "position": [1, 1]}],
		"units": [{"id": "b", "unit": "patriot", "position": [2, 2]}]}).defenses.size() == 2, [])

	# Girit'in görev dosyası yeni şemayla yazılsa aynı listeler çıkar (dosyanın kendisi değiştirilmedi).
	var girit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/girit_strike_v1/mission.json"))
	var rows: Array = []
	var unmatched: Array = []
	for item: Dictionary in girit.defenses:
		rows.append({"id": item.id, "unit": item.defense_id, "position": item.position})
	for item: Dictionary in girit.scenery:
		var unit := ""
		for type: Dictionary in types.values():
			if type.family == "field" and type.kind == item.kind and type.get("tank", "") == item.get("tank", "") and type.target_id == item.get("target_id"):
				unit = type.id
		if unit == "":
			unmatched.append(item.id)
			continue
		var row := {"id": item.id, "unit": unit, "position": item.position, "facing_deg": item.facing_deg}
		if item.has("span"):
			row["span"] = item.span
		rows.append(row)
	for item: Dictionary in girit.field_targets:
		var row: Dictionary = item.duplicate(true)
		row["unit"] = row.target_id
		row.erase("target_id")
		rows.append(row)
	for item: Dictionary in girit.ships:
		var row: Dictionary = item.duplicate(true)
		row["unit"] = types.values().filter(func(t): return t.family == "ship" and t.target_id == item.target_id)[0].id
		row.erase("target_id")
		row.erase("class")
		rows.append(row)
	_check("Girit'teki bütün birlikler kayıttaki bir araç tipine karşılık gelir", unmatched.is_empty(), unmatched)
	var again: Dictionary = Packages.expand_units({"units": rows})
	var same := func(a: Array, b: Array) -> bool:
		if a.size() != b.size():
			return false
		for i in a.size():
			for key: String in a[i]:
				if str(b[i].get(key)) != str(a[i][key]) and not (a[i][key] is float and is_equal_approx(float(b[i].get(key, INF)), a[i][key])):
					return false
		return true
	_check("yeni şemayla yazılan Girit eski listelerin aynısını verir", same.call(girit.defenses, again.defenses) and same.call(girit.scenery, again.scenery)
		and same.call(girit.field_targets, again.field_targets) and same.call(girit.ships, again.ships),
		[again.defenses.size(), again.scenery.size(), again.field_targets.size(), again.ships.size()])

	# Üssü olmayan harita: yalnız `units` listesiyle geçerli bir taarruz görevi kurulur.
	var packages: RefCounted = catalog.packages
	var map_id := "girit"
	var map: Dictionary = packages.maps[map_id]
	DirAccess.make_dir_recursive_absolute("user://test_units_pack")
	var write := func(data: Dictionary) -> Dictionary:
		var file := FileAccess.open("user://test_units_pack/mission.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		return packages._mission({"path": "user://test_units_pack", "id": "test_units", "version": 1, "files": {"mission.json": "x"}})
	var built: Dictionary = write.call({"map_id": map_id, "map_version": map.package_version, "mode": "strike", "start": "base", "units": [
		{"id": "sam", "unit": "s300", "position": [8330, 2720]},
		{"id": "tanks", "unit": "tank_abrams", "position": [9800, 5330], "facing_deg": 350},
		{"id": "depot", "unit": "mountain_depot", "position": [10210, 6260], "facing_deg": 30},
		{"id": "fleet", "unit": "frigate", "route": [[1500, 2600], [2100, 3200], [900, 3200]]}]})
	var ids: Array = built.get("object_spawns", []).map(func(s): return s.id)
	_check("üs parçası olmadan, yalnız units ile taarruz görevi geçerli", built.get("objective") == "strike" and built.air_defense_spawns.size() == 1
		and ids.has("depot") and ids.has("fleet") and ids.has("tanks_1") and ids.has("tanks_4"), ids)
	_check("hiç hedef yoksa görev reddedilir", write.call({"map_id": map_id, "map_version": map.package_version, "mode": "strike", "start": "base",
		"units": [{"id": "sam", "unit": "s300", "position": [8330, 2720]}]}).is_empty(), [])
	_check("geçersiz units satırı görevi reddeder", write.call({"map_id": map_id, "map_version": map.package_version, "mode": "strike", "start": "base",
		"units": [{"id": "x", "unit": "ufo", "position": [1, 1]}]}).is_empty(), [])
	# Bataryadaki araç hedeflerinin yeri görünümle aynı ölçekten gelir (§204).
	var view: Dictionary = ViewSettings.read()
	var unit := {"id": "t", "kind": "tank_battery", "target_id": "tank", "position": [1000.0, 1000.0], "facing_deg": 0.0}
	var near: Array = Packages._unit_targets([unit], {"unit_m": 10.0})
	var far: Array = Packages._unit_targets([unit], {"unit_m": 5.0})
	var spread := func(list: Array) -> float: return absf(float(list[0].position[0]) - float(list[-1].position[0]))
	_check("tank hedeflerinin aralığı harita ölçeğiyle birlikte büyür", near.size() == 4 and is_equal_approx(spread.call(far), spread.call(near) * 2.0)
		and is_equal_approx(ViewSettings.unit_draw(view, 10.0), 2.5) and is_equal_approx(ViewSettings.unit_draw(view, 0.0), float(view["model_scale"])),
		[spread.call(near), spread.call(far)])
	DirAccess.remove_absolute("user://test_units_pack/mission.json")
	DirAccess.remove_absolute("user://test_units_pack")
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
