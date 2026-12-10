extends SceneTree
## Yer nesneleri ortak kiti (2.0 YER-1, KURALLAR §42): ortak malzeme, yüzey türleri, beton zemin kenarı,
## yanık izi, yıkılma biçimleri (kırılma, düşme, eğilme, enkaz, yan yatma, çökme), dayanak ve moloz yığını.
## Çalıştırma: godot --headless --path . --script tests/test_ground_kit.gd

const TargetModels := preload("res://scripts/view3d/target_models.gd")

const SHAPES := [["depot", 36, ""], ["command", 40, ""], ["radar", 30, ""], ["naval", 44, ""], ["bridge", 40, ""],
	["airfield", 60, ""], ["ship", 40, ""], ["convoy", 30, ""], ["air_defense", 28, "gun"], ["air_defense", 26, "manpads"],
	["air_defense", 34, "tracked"], ["air_defense", 38, "vls"], ["air_defense", 44, "long_range"], ["air_defense", 30, ""]]

var _total := 0
var _failed := 0


func _init() -> void:
	# Ortak malzeme: her parça kit gölgelendiricisini kullanır.
	var plain := []
	for item in SHAPES:
		var model: Node3D = TargetModels.build(item[0], float(item[1]), item[2])
		for mesh in _meshes(model):
			var mat := mesh.material_override as ShaderMaterial
			if mat == null or mat.shader != TargetModels.KIT:
				plain.append([item[0], mesh.name])
		model.free()
	_check("bütün hedef parçaları ortak yer malzemesini kullanır", plain.is_empty(), plain)

	var depot: Node3D = TargetModels.build("depot", 36.0)
	var command: Node3D = TargetModels.build("command", 40.0)
	var airfield: Node3D = TargetModels.build("airfield", 60.0)
	var gun: Node3D = TargetModels.build("air_defense", 28.0, "gun")
	_check("yüzey türleri: kemer çatı oluklu sac, kum torbası branda, palet lastik, pist asfalt, zemin beton",
		_has_surface(depot, TargetModels.SHEET) and _has_surface(command, TargetModels.CANVAS)
		and _has_surface(gun, TargetModels.RUBBER) and _has_surface(airfield, TargetModels.ASPHALT)
		and _surface(depot.get_child(0)) == TargetModels.CONCRETE and _has_surface(command, TargetModels.WINDOW), [])
	var unit := float((depot.get_child(0).material_override as ShaderMaterial).get_shader_parameter("unit"))
	_check("desen ölçeği metre cinsinden (model birimi / metre)", is_equal_approx(unit, 2.5), unit)

	# Beton zemin kenarı ve yanık izi
	var apron := depot.get_node_or_null("Apron") as Decal
	_check("beton zeminin kenarı araziye karışır (Decal)", apron != null and apron.texture_albedo != null
		and apron.size.x > 36.0 * 2.0 and gun.get_node_or_null("Apron") == null, apron)
	var scorch := depot.get_node("Scorch")
	_check("yanık izi Decal, sağlamken görünmez, hasarda görünür", scorch.get_child_count() == 2 and scorch.get_child(0) is Decal
		and not scorch.visible, scorch.get_child_count())
	TargetModels.apply_state(depot, 1)
	_check("hafif hasarda yanık izi görünür", scorch.visible, [])

	# Yıkılma biçimleri
	var halls := _fallers(depot).filter(func(n): return n.get_meta("collapse") == "cut")
	var bridge: Node3D = TargetModels.build("bridge", 40.0)
	var ship: Node3D = TargetModels.build("ship", 40.0)
	var convoy: Node3D = TargetModels.build("convoy", 30.0)
	var naval: Node3D = TargetModels.build("naval", 44.0)
	_check("yapı kırılır, kule ve anten düşer, köprü çöker, gemi yan yatar, konvoy yerinde yanar",
		halls.size() >= 4 and gun.get_node("Turret").get_meta("collapse") == "drop" and gun.get_node("Dish").get_meta("collapse") == "drop"
		and _fallers(bridge).all(func(n): return n.get_meta("collapse") == "sag")
		and _fallers(ship).any(func(n): return n.get_meta("collapse") == "list")
		and _fallers(convoy).all(func(n): return n.get_meta("collapse") == "wreck")
		and _fallers(naval).any(func(n): return n.get_meta("collapse") == "bend" and float(n.get_meta("tilt", 0.0)) > 1.0)
		and _fallers(airfield).filter(func(n): return n.get_meta("collapse") == "wreck").size() == 3,
		[halls.size(), gun.get_node("Turret").get_meta("collapse")])

	TargetModels.apply_state(depot, 0)
	_check("sağlamken kırık yok, parçalar yerinde", _meshes(depot).all(func(m): return _cut(m) >= TargetModels.NO_CUT)
		and _fallers(depot).all(func(n): return n.transform.is_equal_approx(n.get_meta("rest"))), [])
	TargetModels.apply_state(depot, 4)
	var hall: Node3D = halls.filter(func(n): return int(n.get_meta("fall")) == 4)[0]
	var hall_cut := float(hall.get_meta("cut_at"))
	var hall_box := TargetModels._rest_box(depot, hall)
	_check("yıkılan duvar yerinde kalır, üstü kırık çizgisiyle silinir", hall.transform.is_equal_approx(hall.get_meta("rest"))
		and _cut(hall) < TargetModels.NO_CUT and hall_cut > hall_box.position.y and hall_cut < hall_box.end.y, [hall_cut, hall_box])
	var wear := float((hall.material_override as ShaderMaterial).get_shader_parameter("wear"))
	_check("hasar sırasına göre yanık payı (devre dışı: 0.52)", is_equal_approx(wear, 0.52), wear)
	var roofs := halls.filter(func(n): return n.has_meta("support"))
	var roof_ok := not roofs.is_empty()
	for roof in roofs:
		var support: Node3D = roof.get_meta("support")
		var roof_mesh := roof as MeshInstance3D
		var to_root: Transform3D = roof_mesh.get_meta("to_root")
		var effective: float = _cut(roof_mesh) + to_root.origin.y
		roof_ok = roof_ok and effective <= float(support.get_meta("cut_at")) + 0.01
	_check("çatı havada kalmaz: dayandığı duvar kırılınca onun çizgisinde kırılır", roof_ok, roofs.size())
	var piles := depot.get_node("Piles")
	_check("kırılan yapının dibinde moloz yığını, sırası gelince görünür", piles.get_child_count() >= 2
		and piles.get_children().all(func(p): return p.visible), piles.get_child_count())
	TargetModels.apply_state(depot, 0)
	_check("sağlam durumda moloz yığını görünmez", piles.get_children().all(func(p): return not p.visible), [])

	TargetModels.apply_state(gun, 3)
	var turret: Node3D = gun.get_node("Turret")
	var rest: Transform3D = turret.get_meta("rest")
	_check("devrilen kule yere iner (KURALLAR §42)", TargetModels.is_fallen(turret, 3) and turret.position.y < rest.origin.y - 2.0
		and turret.basis.y.dot(Vector3.UP) < 0.97 and not TargetModels.is_fallen(turret, 2), [turret.position, rest.origin])
	var again: Node3D = TargetModels.build("air_defense", 28.0, "gun")
	_check("yıkılış her seferinde aynı (görev tohumu gerekmez)",
		(again.get_node("Turret").get_meta("down") as Transform3D).is_equal_approx(turret.get_meta("down")), [])

	var barracks: Node3D = TargetModels.camp_building("barracks", 2.5)
	_check("kışla da ortak malzemeyi kullanır", _meshes(barracks).all(func(m): return m.material_override is ShaderMaterial), [])

	for node in [depot, command, airfield, gun, bridge, ship, convoy, naval, again, barracks]:
		node.free()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		result.append(node)
	if root is MeshInstance3D:
		result.append(root)
	return result


func _fallers(root: Node3D) -> Array:
	return root.find_children("*", "Node3D", true, false).filter(func(n): return n.has_meta("fall"))


func _surface(mesh: MeshInstance3D) -> int:
	return int((mesh.material_override as ShaderMaterial).get_shader_parameter("surface"))


func _has_surface(root: Node3D, kind: int) -> bool:
	return _meshes(root).any(func(m): return _surface(m) == kind)


## Parçanın kırık yüksekliği (kendi ağ uzayında w); kırık yoksa NO_CUT.
func _cut(mesh: MeshInstance3D) -> float:
	var plane: Variant = mesh.get_instance_shader_parameter("cut_plane")
	return (plane as Vector4).w if plane is Vector4 else TargetModels.NO_CUT


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
