extends SceneTree
## Harita ölçeği (KURALLAR §117): `unit_m` (metre / birim) değişince menziller, üs yapıları, bitki maskesi ve
## dayanım çarpanı aynı gerçek boyu verir. Girit 10 m/birimdir; burada aynı üs 20 m/birimlik haritada kurulur.
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const RealRange := preload("res://scripts/systems/real_range.gd")
const Buildings := preload("res://scripts/view3d/base_buildings.gd")
const AirBaseView := preload("res://scripts/view3d/air_base_view.gd")
const NavalBaseView := preload("res://scripts/view3d/naval_base_view.gd")
const SightRules := preload("res://scripts/systems/sight_rules.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
var _total := 0
var _failed := 0


func _init() -> void:
	await process_frame
	var catalog := Catalog.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	var girit: Dictionary = catalog.get_map("girit")
	var reference: Dictionary = ViewSettings.read()["range_scale"]

	# Menzil: aynı gerçek uzaklık, birim sayısı ölçekle ters orantılı.
	var at_10 := RealRange.units(360.0, 10.0, reference)
	var at_20 := RealRange.units(360.0, 20.0, reference)
	_check("MAM-C 7,8 km: 10 m/birimde 778, 20 m/birimde 389 birim", absf(at_10 - 777.6) < 0.1 and absf(at_20 - 388.8) < 0.1, [at_10, at_20])
	_check("iki ölçekte de aynı km", absf(RealRange.km(at_10, 10.0, reference) - RealRange.km(at_20, 20.0, reference)) < 0.001
		and absf(RealRange.km(360.0, 0.0, reference) - 7.776) < 0.001, RealRange.km(at_10, 10.0, reference))
	_check("ölçeksiz haritada değer değişmez", RealRange.units(360.0, 0.0, reference) == 360.0
		and not RealRange.converter({}, reference).is_valid() and RealRange.converter({"unit_m": 20.0}, reference).call(360.0) == at_20, null)

	# Eğik menzil: gerçek ölçekte sıkıştırma yok. 10 km menzilli savunma, 6 km yükseklikteki uçağa yerde 8 km erişir.
	var sight := SightRules.new(null, null, null, ViewSettings.read())
	sight.unit_m = 20.0
	_check("eğik menzil gerçek ölçekte (10 km, 6 km yükseklik → 8 km = 400 birim)", absf(sight.horizontal_reach(500.0, 6000.0) - 400.0) < 0.01
		and sight.horizontal_reach(500.0, 10000.0) == 0.0, sight.horizontal_reach(500.0, 6000.0))

	# Hava üssü: Kastelli, 10 m/birimde ve konumları yarıya indirilmiş haliyle 20 m/birimde.
	var site: Dictionary = girit.air_bases[1]
	var half: Array = Buildings.rescaled([site], 2.0)
	_check("ölçekleme kaynağı değiştirmez", site.runways[0].from == girit.air_bases[1].runways[0].from
		and absf(half[0].runways[0].from[0] * 2.0 - site.runways[0].from[0]) < 0.001 and half[0].buildings[0].size_m == site.buildings[0].size_m, null)
	var flat := func(_p: Vector2) -> float: return 3.0
	var full_view := AirBaseView.new()
	root.add_child(full_view)
	full_view.build([site], flat)
	var half_view := AirBaseView.new()
	root.add_child(half_view)
	half_view.build(half, func(_p: Vector2) -> float: return 1.5, Vector2.ZERO, 20.0)
	var same := full_view.parts.size() == half_view.parts.size() and full_view.parts.size() > 10
	for path: String in full_view.parts:
		var a: Node3D = full_view.parts[path]
		var b: Node3D = half_view.parts.get(path)
		if b == null or a.global_position.distance_to(b.global_position * 2.0) > 0.01 \
				or absf(b.global_transform.basis.get_scale().x - a.global_transform.basis.get_scale().x * 0.5) > 0.001:
			same = false
	_check("20 m/birimde her parça yarı konumda ve yarı boyda", same, half_view.parts.size())
	var runway: Dictionary = site.runways[0]
	var middle := (Vector2(runway.from[0], runway.from[1]) + Vector2(runway.to[0], runway.to[1])) * 0.5
	_check("kaplama ve bitki maskesi dünya biriminde", full_view.paved(middle) and half_view.paved(middle * 0.5) and half_view.blocks(middle * 0.5)
		and not half_view.paved(middle), null)
	_check("sınır kutusu yarıya iner", half_view.bounds.size.distance_to(full_view.bounds.size * 0.5) < 0.01
		and half_view.bounds.position.distance_to(full_view.bounds.position * 0.5) < 0.01, [full_view.bounds, half_view.bounds])

	# Deniz üssü ve bitki temizliği.
	var naval: Array = girit.naval_bases
	var naval_half: Array = Buildings.rescaled(naval, 2.0)
	var port := NavalBaseView.new()
	root.add_child(port)
	port.build(naval, flat)
	var port_half := NavalBaseView.new()
	root.add_child(port_half)
	port_half.build(naval_half, func(_p: Vector2) -> float: return 1.5, Vector2.ZERO, 20.0)
	var ship: Node3D = port.parts["souda/ships/0"]
	var ship_half: Node3D = port_half.parts["souda/ships/0"]
	_check("gemi yarı konumda ve yarı boyda", ship.global_position.distance_to(ship_half.global_position * 2.0) < 0.01
		and absf(ship_half.global_transform.basis.get_scale().z / ship.global_transform.basis.get_scale().z - 0.5) < 0.001, null)
	var discs: Array = NavalBaseView.clearing(naval)
	var discs_half: Array = NavalBaseView.clearing(naval_half, Vector2.ZERO, 20.0)
	_check("bitki temizliği daireleri yarıya iner", discs.size() == discs_half.size()
		and (discs[0][0] as Vector2).distance_to(discs_half[0][0] * 2.0) < 0.01 and absf(discs[0][1] - discs_half[0][1] * 2.0) < 0.01, null)

	# Dayanım: çarpan haritanın boyundan türer; iki kat büyük haritada daha büyük çıkar.
	_check("Girit dayanım çarpanı türetildi: 2", girit.get("endurance_scale") == 2.0, girit.get("endurance_scale"))
	var big := {"has_base": true, "world_size": [girit.world_size[0] * 2, girit.world_size[1] * 2],
		"spawn_points": [{"position": [girit.spawn_points[0].position[0] * 2, girit.spawn_points[0].position[1] * 2]}], "endurance": girit.get("endurance", {})}
	catalog._derive_endurance(big)
	var small := big.duplicate(true)
	small.erase("endurance_scale")
	small.world_size = [1200, 1200]
	small.spawn_points[0].position = [600, 600]
	catalog._derive_endurance(small)
	var fixed := {"has_base": true, "endurance_scale": 3.0, "world_size": [100, 100], "spawn_points": [{"position": [1, 1]}]}
	catalog._derive_endurance(fixed)
	_check("iki kat büyük haritada çarpan 4, küçük haritada 1, elle verilen korunur",
		big.endurance_scale == 4.0 and small.endurance_scale == 1.0 and fixed.endurance_scale == 3.0, [big.endurance_scale, small.endurance_scale])
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
