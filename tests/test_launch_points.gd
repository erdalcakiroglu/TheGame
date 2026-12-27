extends SceneTree
## Ortak araç yapısı, 5. adım (KURALLAR §207): her kara savunmasının füzesi kendi fırlatıcısının ağzından çıkar;
## tank ve obüs imhadan önce kademeli kararır.

const TargetModels := preload("res://scripts/view3d/target_models.gd")
const UnitDamage := preload("res://scripts/view3d/unit_damage.gd")
const UnitMeshes := preload("res://scripts/view3d/unit_meshes.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame   # modeller ölçülmeden önce sahne ağacı çalışır olmalı
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	var vertical := {"hisar_a": true, "hisar_o": true, "samp_t": true, "tor_m1": true, "s300": true, "siper": false, "patriot": false}
	for defense: Dictionary in catalog._air_defense.values():
		var visual: Dictionary = defense["visual"]
		if not visual.has("size_m"):   # gemi üstü ve eski harita savunmaları kapsam dışı
			continue
		var id := str(defense["id"])
		var model: Node3D = TargetModels.build("air_defense", float(visual["size"]), str(visual.get("model", "")))
		root.add_child(model)
		var mouths: Array = model.find_children("*", "Node3D", true, false).filter(func(n): return n.has_meta("muzzle"))
		var box := _bounds(model)
		var inside := true
		var high := true
		for node: Node3D in mouths:
			var at: Vector3 = TargetModels.mouth_point(node)
			var own := _bounds(node)
			inside = inside and box.grow(0.6).has_point(at) and own.grow(0.6).has_point(at)
			high = high and at.y > 1.0 * TargetModels.UNIT * 0.5   # yerden en az yarım metre yukarıda
		_check("%s: fırlatıcının ağzı işaretli, modelin ve kendi parçasının üstünde" % id, not mouths.is_empty() and inside and high,
			[mouths.size(), mouths.map(func(n): return TargetModels.mouth_point(n))])
		var counts := {"korkut": 2, "hisar_a": 2, "s300": 4, "patriot": 2}
		_check("%s: fırlatıcı sayısı ve tanımı veri dosyasından (§208)" % id, mouths.size() == int(counts.get(id, 1))
			and TargetModels.launchers().has(str(visual.get("model", ""))), mouths.map(func(n): return n.name))
		# Hasar sırası veride (§209): modeldeki her adlı yıkılan parça tabloda vardır ve değerini oradan alır.
		var stages: Dictionary = TargetModels._unit_data()["damage_stages"].get(str(visual.get("model", "")), {})
		var named: Array = model.find_children("*", "Node3D", true, false).filter(
			func(n): return n.has_meta("fall") and not str(n.name).begins_with("@") and not n is MeshInstance3D)
		_check("%s: yıkılan parçaların sırası veri dosyasından" % id, not stages.is_empty()
			and named.all(func(n): return stages.has(str(n.name)) and int(stages[str(n.name)]) == int(n.get_meta("fall")))
			and stages.keys().all(func(k): return model.find_child(k, true, false) != null),
			named.filter(func(n): return not stages.has(str(n.name))).map(func(n): return n.name))
		if vertical.has(id):
			_check("%s: fırlatma biçimi (dik / eğik) ve ağız parlaması modelde bildirilir" % id,
				bool(model.get_meta("vertical_launch", false)) == vertical[id]
				and (bool(model.get_meta("launch_blast", false)) or str(model.get_meta("missile", "")) != ""), model.get_meta_list())
		if id == "korkut":
			_check("korkut: top atışında füze dumanı yok", not bool(model.get_meta("launch_blast", false)), [])
		if id == "hisar_a":   # dikilen blok: ağız blokla birlikte yükselir
			var up: Vector3 = TargetModels.mouth_point(mouths[0])
			var top := _bounds(mouths[0])
			TargetModels.deploy(model, false, 0, 100.0, true)
			var stowed: Vector3 = TargetModels.mouth_point(mouths[0])
			_check("hisar_a: dikili blokta ağız bloğun tepesinde, yatıkken daha alçakta",
				is_equal_approx(up.y, top.end.y) and stowed.y < up.y - 1.0, [up, top.end, stowed])
		model.free()

	# Kademeli yanık: araca özel malzeme, durumla artar, paylaşılan ağ etkilenmez, durum 0'da geri alınır.
	var mesh: ArrayMesh = UnitMeshes.mesh("tank_leopard")
	var first := MeshInstance3D.new()
	var second := MeshInstance3D.new()
	first.mesh = mesh
	second.mesh = mesh
	var wear := func(node: MeshInstance3D) -> float:
		var mat := node.get_active_material(0) as ShaderMaterial
		var value: Variant = mat.get_shader_parameter("wear")
		return float(value) if value != null else 0.0
	UnitDamage.wear_meshes([first], 2)
	var light: float = wear.call(first)
	UnitDamage.wear_meshes([first], 3)
	_check("tank hasar durumuyla kademeli kararır", is_equal_approx(light, TargetModels.WEAR[2]) and is_equal_approx(wear.call(first), TargetModels.WEAR[3]),
		[light, wear.call(first)])
	_check("aynı ağı paylaşan öbür tank etkilenmez", is_zero_approx(wear.call(second)) and second.get_surface_override_material(0) == null, wear.call(second))
	UnitDamage.wear_meshes([first], 0)
	_check("durum sıfırlanınca boya eski hâline döner", first.get_surface_override_material(0) == null, [])
	_check("obüs de aynı malzemeyle kararır", (func() -> bool:
		var gun := MeshInstance3D.new()
		gun.mesh = UnitMeshes.mesh("howitzer")
		UnitDamage.wear_meshes([gun], 3)
		var ok: bool = gun.mesh != null and is_equal_approx(wear.call(gun), TargetModels.WEAR[3])
		gun.free()
		return ok).call(), [])
	first.free()
	second.free()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Düğümün altındaki bütün ağların dünya kutusu.
func _bounds(node: Node3D) -> AABB:
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	var box := AABB()
	for i in meshes.size():
		var part: AABB = (meshes[i] as MeshInstance3D).global_transform * (meshes[i] as MeshInstance3D).get_aabb()
		box = part if i == 0 else box.merge(part)
	return box


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
