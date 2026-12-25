extends SceneTree
## Mühimmatın uçaktan çıkış noktası (KURALLAR §201): atılan tipi taşıyan askıdan çıkar,
## askıdan fazla yük varken de kanattan çıkar, askısız uçakta gövde altından çıkar.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const Aircraft := preload("res://scripts/entities/aircraft.gd")
const AircraftView := preload("res://scripts/view3d/aircraft_view.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	var cfg := ViewSettings.read()

	# TB2: dört askı. Karışık yükte MAM-L içteki, MAM-C dıştaki askılardan çıkar.
	var made := _view(catalog, cfg, "uav_tb2", {"standard": 2, "light": 2})
	var plane: Node2D = made[0]
	var view: Node3D = made[1]
	var inner := _offsets(view, [0, 1])
	var outer := _offsets(view, [2, 3])
	plane.consume_ammo("standard")
	var first := _local(view, view.get_release_point())
	_check("karışık yükte MAM-L içteki askıdan çıkar", inner.any(func(p): return p.is_equal_approx(first)), [first, inner])
	plane.consume_ammo("light")
	var second := _local(view, view.get_release_point())
	_check("karışık yükte MAM-C dıştaki askıdan çıkar", outer.any(func(p): return p.is_equal_approx(second)), [second, outer])
	# Kalan mühimmat yer değiştirmez: boşalan iki askı boş kalır, diğer ikisi kendi mühimmatını taşır.
	var slots: Array = view._stations.map(func(s): return str(s.get_node("Store").get_meta("munition_id")) if s.get_node("Store").visible else "")
	_check("atıştan sonra kalan mühimmat kendi askısında kalır", slots == ["", "standard", "", "light"], slots)
	_check("çıkış noktası bir kez okunur, sonra gövde altına döner",
		view.get_release_point().is_equal_approx(view.position + Vector3.DOWN * 3), [])

	# Askıdan fazla yük: hiçbir askı boşalmaz, mühimmat yine kanattan çıkar ve askılar sırayla kullanılır.
	made = _view(catalog, cfg, "uav_tb2", {"light": 8})
	plane = made[0]
	view = made[1]
	var all := _offsets(view, [0, 1, 2, 3])
	var used := {}
	for i in 4:
		plane.consume_ammo("light")
		var point := _local(view, view.get_release_point())
		_check("fazla yükte atış %d kanat askısından çıkar" % (i + 1), all.any(func(p): return p.is_equal_approx(point)), point)
		used[point.snappedf(0.01)] = true
	_check("fazla yükte dört askı sırayla kullanılır, kanat dolu kalır", used.size() == 4 and view.get_shown_stores().size() == 4,
		[used.keys(), view.get_shown_stores()])

	# Askıdan fazla karışık yük: her tip askı alır (çift çift), yedekteki aynı tiple askı dolu kalır.
	made = _view(catalog, cfg, "uav_tb2", {"standard": 4, "light": 4})
	plane = made[0]
	view = made[1]
	_check("fazla karışık yükte iki tip de kanatta", view.get_shown_stores() == ["standard", "standard", "light", "light"], view.get_shown_stores())
	plane.consume_ammo("light")
	var third := _local(view, view.get_release_point())
	_check("yedek varken askı dolu kalır, mühimmat o askıdan çıkar", view.get_shown_stores() == ["standard", "standard", "light", "light"]
		and _offsets(view, [2, 3]).any(func(p): return p.is_equal_approx(third)), [third, view.get_shown_stores()])
	plane.set_loadout({"standard": 2})
	_check("yeni yüklemede askılar yeniden dağıtılır", view.get_shown_stores() == ["standard", "standard"], view.get_shown_stores())
	# Hangar ve hazırlık önizlemesi aynı dağılımı kullanır (Kit.show_stores, askıdan fazla yük).
	var Kit := load("res://scripts/view3d/aircraft/kit.gd")
	var rounds: Array = Kit.rounds_of({"standard": 4, "light": 4}, ["light", "standard"], cfg.store_scale)
	Kit.show_stores(view._stations, rounds, cfg.store_scale, cfg.store_shape)
	_check("önizleme fazla karışık yükte uçuşla aynı dizilir", view.get_shown_stores() == ["standard", "standard", "light", "light"],
		view.get_shown_stores())

	# Askısı olmayan uçak (Valkyrie): gövde altı.
	made = _view(catalog, cfg, "uav_valkyrie", {"gbu39": 2})
	plane = made[0]
	view = made[1]
	plane.consume_ammo("gbu39")
	_check("askısız uçakta mühimmat gövde altından çıkar", view.get_release_point().is_equal_approx(view.position + Vector3.DOWN * 3), [])

	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _view(catalog: RefCounted, cfg: Dictionary, type_id: String, loadout: Dictionary) -> Array:
	var plane := Aircraft.new()
	var view := AircraftView.new()
	plane.setup(catalog.get_aircraft(type_id), Vector2.ZERO, Vector2(500, 500))
	plane.set_loadout(loadout)
	view.setup(plane, type_id, "X", 2.0, cfg.store_scale, cfg.store_shape)
	return [plane, view]


## İstasyonların gövde içindeki konumları (istasyon sırası: içten dışa).
func _offsets(view: Node3D, indexes: Array) -> Array:
	return indexes.map(func(i): return (view._stations[i] as Node3D).position)


func _local(view: Node3D, world: Vector3) -> Vector3:
	var body := view.get_node("Body") as Node3D
	return (view.transform * body.transform).affine_inverse() * world


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
