extends SceneTree
## Yer nesneleri ortak kiti (2.0 YER-1, KURALLAR §42): ortak malzeme, yüzey türleri, beton zemin kenarı,
## yanık izi, yıkılma biçimleri (kırılma, düşme, eğilme, enkaz, yan yatma, çökme), dayanak ve moloz yığını.
## KORKUT Blender modeli ve nişan alan parçalar (2.0 YER-2 KORKUT-3): kule döner, namlu ve takip radarı yükselir.
## HİSAR A+ Blender modeli (2.0 YER-2 HİSAR): fırlatıcılar, direk, dönen radar, uçağa dönen E/O.
## HİSAR O+ fırlatma aracı: kapalıyken kanister bloğu kasaya yatar, direk iner; açılınca dikilir (açılma).
## Çalıştırma: godot --headless --path . --script tests/test_ground_kit.gd

const CampLayout := preload("res://scripts/view3d/camp_layout.gd")
const SoldierGroup := preload("res://scripts/view3d/soldier_group.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")

const SHAPES := [["depot", 36, ""], ["command", 40, ""], ["radar", 30, ""], ["naval", 44, ""], ["bridge", 40, ""],
	["airfield", 60, ""], ["ship", 40, ""], ["convoy", 30, ""], ["air_defense", 28, "gun"], ["air_defense", 26, "manpads"],
	["air_defense", 34, "tracked"], ["air_defense", 38, "vls"], ["air_defense", 44, "long_range"], ["air_defense", 30, ""],
	["air_defense", 44, "samp_t"], ["thaad", 46, ""],
	["air_defense", 34, "tor_m1"], ["air_defense", 64, "s300"], ["air_defense", 44, "patriot"]]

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
	var depot_pad := depot.get_child(0).material_override as ShaderMaterial
	var command_pad := command.get_child(0).material_override as ShaderMaterial
	_check("avlu işaretleri beton genişliğini izler",
		depot_pad.get_shader_parameter("yard") == 1 and command_pad.get_shader_parameter("yard") == 2
		and is_equal_approx(depot_pad.get_shader_parameter("pad_half"), 36.0 / depot_pad.get_shader_parameter("unit"))
		and is_equal_approx(command_pad.get_shader_parameter("pad_half"), 40.0 / command_pad.get_shader_parameter("unit")), [])
	_check("apron boyası", _meshes(airfield).any(func(m): return m.material_override.get_shader_parameter("yard") == 3), [])
	_check("çatı arması", _meshes(command.get_node("Roof")).any(func(m): return m.material_override.get_shader_parameter("yard") == 4), [])
	var gun: Node3D = TargetModels.build("air_defense", 28.0, "gun")
	_check("yüzey türleri: kemer çatı oluklu sac, kum torbası branda, palet lastik, pist asfalt, zemin beton",
		_has_surface(depot, TargetModels.SHEET) and _has_surface(command, TargetModels.CANVAS)
		and _has_surface(gun, TargetModels.RUBBER) and _has_surface(airfield, TargetModels.ASPHALT)
		and _surface(depot.get_child(0)) == TargetModels.CONCRETE and _has_surface(command, TargetModels.WINDOW), [])
	# Uzaklık sadeleştirmesi (YER-6): Blender modelinin birleşik ağları LOD taşır, üçgenleri değişmez
	var lodded := 0
	var parts := 0
	var same := true
	for mesh in _meshes(depot):
		if mesh.mesh is ArrayMesh and mesh.mesh.has_meta("lods"):   # Blender modelinden birleşen ağlar
			if mesh.mesh.get_faces().size() / 3 > 1000:   # sadeleşecek kadar büyük ağ
				parts += 1
				lodded += 1 if int(mesh.mesh.get_meta("lods", 0)) > 0 else 0
	var flat := ArrayMesh.new()
	flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (SphereMesh.new() as SphereMesh).get_mesh_arrays())
	same = TargetModels._with_lods(flat).get_faces().size() == flat.get_faces().size()
	_check("Blender modelinin büyük birleşik ağları uzaklık sadeleştirmesi (LOD) taşır, asıl ağ aynı kalır",
		parts > 0 and lodded == parts and same, [parts, lodded, same])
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
		halls.size() >= 4 and gun.get_node("TurretA").get_meta("collapse") == "drop" and gun.get_node("TurretA/GunA").get_meta("collapse") == "bend"
		and gun.get_node("Dish").get_meta("collapse") == "drop"
		and _fallers(bridge).all(func(n): return n.get_meta("collapse") == "sag")
		and _fallers(ship).any(func(n): return n.get_meta("collapse") == "list")
		and _fallers(convoy).all(func(n): return n.get_meta("collapse") == "wreck")
		and _fallers(naval).any(func(n): return n.get_meta("collapse") == "bend" and float(n.get_meta("tilt", 0.0)) > 1.0)
		and _fallers(airfield).filter(func(n): return n.get_meta("collapse") == "wreck").size() == 3,
		[halls.size(), gun.get_node("TurretA").get_meta("collapse")])

	TargetModels.apply_state(depot, 0)
	_check("sağlamken kırık yok, parçalar yerinde", _meshes(depot).all(func(m): return _cut(m) >= TargetModels.NO_CUT)
		and _fallers(depot).all(func(n): return n.transform.is_equal_approx(n.get_meta("rest"))), [])
	TargetModels.apply_state(depot, 4)
	var hall: Node3D = halls.filter(func(n): return int(n.get_meta("fall")) == 4)[0]
	var hall_cut := float(hall.get_meta("cut_at"))
	var hall_box := TargetModels._rest_box(depot, hall)
	var hall_mesh: MeshInstance3D = _meshes(hall)[0]   # Blender modelinde grup düğümü, ağlar altında
	_check("yıkılan duvar yerinde kalır, üstü kırık çizgisiyle silinir", hall.transform.is_equal_approx(hall.get_meta("rest"))
		and _cut(hall_mesh) < TargetModels.NO_CUT and hall_cut > hall_box.position.y and hall_cut < hall_box.end.y, [hall_cut, hall_box])
	var wear := float((hall_mesh.material_override as ShaderMaterial).get_shader_parameter("wear"))
	_check("hasar sırasına göre yanık payı (devre dışı: 0.52)", is_equal_approx(wear, 0.52), wear)
	var roofs := halls.filter(func(n): return n.has_meta("support"))
	var roof_ok := not roofs.is_empty()
	for roof in roofs:
		var support: Node3D = roof.get_meta("support")
		for roof_mesh: MeshInstance3D in _meshes(roof):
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
	var turret: Node3D = gun.get_node("TurretA")
	var rest: Transform3D = turret.get_meta("rest")
	_check("devrilen kule yere iner (KURALLAR §42)", TargetModels.is_fallen(turret, 3) and turret.position.y < rest.origin.y - 2.0
		and turret.basis.y.normalized().dot(Vector3.UP) < 0.97 and not TargetModels.is_fallen(turret, 2), [turret.position, rest.origin])
	var again: Node3D = TargetModels.build("air_defense", 28.0, "gun")
	_check("yıkılış her seferinde aynı (görev tohumu gerekmez)",
		(again.get_node("TurretA").get_meta("down") as Transform3D).is_equal_approx(turret.get_meta("down")), [])

	_depot_tests()
	_command_tests()
	_radar_tests()
	_airfield_tests()
	_naval_tests()
	_bridge_tests()
	_patrol_tests()
	_convoy_tests()
	_aim_tests()
	_hisar_tests()
	_hisar_o_tests()
	_siper_tests()
	_samp_t_thaad_tests()

	var barracks: Node3D = TargetModels.camp_building("barracks", 2.5)
	_check("kışla da ortak malzemeyi kullanır", _meshes(barracks).all(func(m): return m.material_override is ShaderMaterial), [])
	_camp_tests(barracks)
	_soldier_tests()

	for node in [depot, command, airfield, gun, bridge, ship, convoy, naval, again, barracks]:
		node.free()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Depo (Blender modeli, 2.0 YER-3): gerçek ölçülü yapı grupları, toprak örtü, oluk yönü, hasar sırası ve biçimleri.
func _depot_tests() -> void:
	var depot: Node3D = TargetModels.build("depot", 36.0)
	var names := ["Crate", "ContTop", "Cont", "TankA", "TankB", "Roof", "Hall", "IglooDoor", "Headwall", "Pump", "Mast"]
	var missing := names.filter(func(n): return depot.get_node_or_null(n) == null)
	_check("depo modelinde ambar, çatı, sığınak, tanklar, konteynerler, sandıklar, direk", missing.is_empty(), missing)
	var fit := TargetModels._rest_box(depot, depot.get_node("Hull"))
	for n in names:
		fit = fit.merge(TargetModels._rest_box(depot, depot.get_node(n)))
	_check("depo beton zemine sığar (72 x 61 birim)", fit.size.x <= 72.0 and fit.size.z <= 61.2 and fit.position.y > 0.0, fit)
	_check("sığınağın üstü otlu toprak, ambar oluklu sac", _has_surface(depot, TargetModels.EARTH)
		and _has_surface(depot.get_node("Hall"), TargetModels.SHEET), [])
	var ribs := _meshes(depot).filter(func(m): return _surface(m) == TargetModels.SHEET).map(
		func(m): return (m.material_override as ShaderMaterial).get_shader_parameter("rib_axis"))
	_check("oluklar parçanın yönünde (duvar dik, kepenk yatay)", ribs.has(Vector3.RIGHT * TargetModels.UNIT)
		and ribs.has(Vector3.BACK * TargetModels.UNIT) and ribs.has(Vector3.UP * TargetModels.UNIT), ribs)
	var parts := 0   # modelden gelen ağlar (moloz ve yığınlar ortak kitten)
	for n in names + ["Hull"]:
		parts += _meshes(depot.get_node(n)).size()
	_check("aynı malzemeli parçalar birleşir (227 parça → en çok 40 çizim)", parts <= 40, parts)
	var order := {}
	for n in names:
		order[n] = int(depot.get_node(n).get_meta("fall"))
	_check("hasar sırası: sandıklar, sonra tank ve çatı, en son ambar ve sığınak duvarı", order["Crate"] == 1
		and order["TankA"] == 2 and order["Roof"] == 2 and order["TankB"] == 3 and order["Hall"] == 4 and order["Headwall"] == 4, order)
	_check("çatı ambar duvarına dayanır", depot.get_node("Roof").get_meta("support", null) == depot.get_node("Hall"), [])
	TargetModels.apply_state(depot, 2)
	var door: Node3D = depot.get_node("IglooDoor")
	_check("sığınak kapısı fırlar, öne yere yatar", door.basis.y.normalized().dot(Vector3.UP) < 0.3
		and door.position.x > (door.get_meta("rest") as Transform3D).origin.x, [door.position, door.basis.y])
	_check("orta hasarda ambar duvarı ayakta, çatı kırık", _cut(_meshes(depot.get_node("Hall"))[0]) >= TargetModels.NO_CUT
		and _cut(_meshes(depot.get_node("Roof"))[0]) < TargetModels.NO_CUT, [])
	depot.free()


## Komuta tesisi (Blender modeli, 2.0 YER-3): sığınak, harekât katı, kule, çanak; hasar sırası ve dayanaklar.
func _command_tests() -> void:
	var command: Node3D = TargetModels.build("command", 40.0)
	var names := ["Tower", "Roof", "Satcom", "Upper", "Shelter", "Gen", "HescoE", "Bunker", "Blast"]
	var missing := names.filter(func(n): return command.get_node_or_null(n) == null)
	_check("komuta modelinde sığınak, harekât katı, kule, çanak, kabin, jeneratör, duvarlar", missing.is_empty(), missing)
	var fit := TargetModels._rest_box(command, command.get_node("Hull"))
	for n in names:
		fit = fit.merge(TargetModels._rest_box(command, command.get_node(n)))
	_check("komuta tesisi beton zemine sığar (80 x 68 birim)", fit.size.x <= 80.0 and fit.size.z <= 68.0 and fit.position.y > 0.0, fit)
	_check("toprak set, sıva, HESCO kumaşı, cam", _has_surface(command, TargetModels.EARTH)
		and _has_surface(command.get_node("HescoE"), TargetModels.CANVAS) and _has_surface(command.get_node("Upper"), TargetModels.WINDOW), [])
	var parts := 0
	for n in names + ["Hull"]:
		parts += _meshes(command.get_node(n)).size()
	_check("aynı malzemeli parçalar birleşir (347 parça → en çok 45 çizim)", parts <= 45, parts)
	var order := {}
	for n in names:
		order[n] = int(command.get_node(n).get_meta("fall"))
	_check("hasar sırası: kule, sonra çatı ve çanak, harekât katı, en son sığınak", order["Tower"] == 1 and order["Roof"] == 2
		and order["Satcom"] == 2 and order["Upper"] == 3 and order["Bunker"] == 4 and order["Blast"] == 4, order)
	_check("çatı harekât katına, harekât katı sığınağa dayanır",
		command.get_node("Roof").get_meta("support", null) == command.get_node("Upper")
		and command.get_node("Upper").get_meta("support", null) == command.get_node("Bunker"), [])
	TargetModels.apply_state(command, 1)
	var tower: Node3D = command.get_node("Tower")
	var rest: Transform3D = tower.get_meta("rest")
	_check("hafif hasarda kule dibinden tesisin içine eğilir", tower.basis.y.normalized().dot(Vector3.UP) < 0.95
		and tower.basis.y.x < 0.0 and tower.position.distance_to(rest.origin) < 0.01, [tower.basis.y, tower.position, rest.origin])
	TargetModels.apply_state(command, 2)
	var satcom: Node3D = command.get_node("Satcom")
	_check("orta hasarda çanak yere düşer, harekât katı ayakta", TargetModels.is_fallen(satcom, 2)
		and satcom.position.y < (satcom.get_meta("rest") as Transform3D).origin.y - 1.0
		and _cut(_meshes(command.get_node("Upper"))[0]) >= TargetModels.NO_CUT
		and _cut(_meshes(command.get_node("Roof"))[0]) < TargetModels.NO_CUT, [satcom.position])
	TargetModels.apply_state(command, 4)
	_check("devre dışıda sığınak kırık, toprak set yerinde", _cut(_meshes(command.get_node("Bunker"))[0]) < TargetModels.NO_CUT
		and _cut(_meshes(command.get_node("Hull"))[0]) >= TargetModels.NO_CUT, [])
	command.free()


## Radar istasyonu (Blender modeli, 2.0 YER-3): kule üstünde kendi ekseninde dönen anten, bina, radom; hasar sırası.
func _radar_tests() -> void:
	var radar: Node3D = TargetModels.build("radar", 30.0)
	var names := ["Gen", "Fuel", "Radome", "Shelter", "Dish", "Ops", "Tower"]
	var missing := names.filter(func(n): return radar.get_node_or_null(n) == null)
	_check("radar modelinde kule, anten, bina, radom, kabin, jeneratör, yakıt tankı", missing.is_empty(), missing)
	var fit := TargetModels._rest_box(radar, radar.get_node("Hull"))
	for n in names:
		fit = fit.merge(TargetModels._rest_box(radar, radar.get_node(n)))
	_check("radar istasyonu beton zemine sığar (60 x 51 birim)", fit.size.x <= 60.0 and fit.size.z <= 51.0 and fit.position.y > 0.0, fit)
	var dish: Node3D = radar.find_child("Dish*", true, false)
	var tower_box := TargetModels._rest_box(radar, radar.get_node("Tower"))
	_check("dönen anten kulenin tepesinde, dönme ekseni kule ortasında", dish == radar.get_node("Dish")
		and absf(dish.position.x - tower_box.get_center().x) < 0.5 and absf(dish.position.z - tower_box.get_center().z) < 0.5
		and dish.position.y > tower_box.end.y - 6.0, [dish.position, tower_box])
	var parts := 0
	for n in names + ["Hull"]:
		parts += _meshes(radar.get_node(n)).size()
	_check("aynı malzemeli parçalar birleşir (355 parça → en çok 40 çizim)", parts <= 40, parts)
	var order := {}
	for n in names:
		order[n] = int(radar.get_node(n).get_meta("fall"))
	_check("hasar sırası: jeneratör ve yakıt, radom ve kabin, anten ve bina, en son kule", order["Gen"] == 1 and order["Fuel"] == 1
		and order["Radome"] == 2 and order["Shelter"] == 2 and order["Dish"] == 3 and order["Ops"] == 3 and order["Tower"] == 4, order)
	_check("radom binanın çatısına dayanır", radar.get_node("Radome").get_meta("support", null) == radar.get_node("Ops"), [])
	TargetModels.apply_state(radar, 2)
	_check("orta hasarda anten yerinde, radom kırık", not TargetModels.is_fallen(dish, 2)
		and _cut(_meshes(radar.get_node("Radome"))[0]) < TargetModels.NO_CUT, [])
	TargetModels.apply_state(radar, 3)
	_check("ağır hasarda anten kopup yere düşer", TargetModels.is_fallen(dish, 3)
		and dish.position.y < (dish.get_meta("rest") as Transform3D).origin.y - 8.0, dish.position)
	TargetModels.apply_state(radar, 4)
	var tower: Node3D = radar.get_node("Tower")
	_check("devre dışıda kule dibinden tesisin içine eğilir", tower.basis.y.x < -0.3, tower.basis.y)
	radar.free()


## Havaalanı (Blender modeli, 2.0 YER-3): pist, uçaklar, sığınak, kule, tanklar; hasarla beliren pist kraterleri.
func _airfield_tests() -> void:
	var airfield: Node3D = TargetModels.build("airfield", 60.0)
	var names := ["Jet1", "Jet2", "Jet3", "Tower", "TankA", "TankB", "HasDoor", "Has"]
	var craters := ["Crater1", "Crater2", "Crater3"]
	var missing := (names + craters).filter(func(n): return airfield.get_node_or_null(n) == null)
	_check("havaalanı modelinde pist, üç uçak, sığınak ve kapısı, kule, iki tank, üç krater", missing.is_empty(), missing)
	var fit := TargetModels._rest_box(airfield, airfield.get_node("Hull"))
	for n in names + craters:
		fit = fit.merge(TargetModels._rest_box(airfield, airfield.get_node(n)))
	_check("havaalanı beton zemine sığar (120 x 102 birim)", fit.size.x <= 120.0 and fit.size.z <= 102.0 and fit.position.y > 0.0, fit)
	_check("pist asfalt, sığınak kapısı kendi grubunda (önek sırası)", _has_surface(airfield.get_node("Hull"), TargetModels.ASPHALT)
		and airfield.get_node("Has").find_child("*Door*", true, false) == null, [])
	var parts := 0
	for n in names + craters + ["Hull"]:
		parts += _meshes(airfield.get_node(n)).size()
	_check("aynı malzemeli parçalar birleşir (285 parça → en çok 60 çizim)", parts <= 60, parts)
	var shown := func(state: int) -> Array:
		TargetModels.apply_state(airfield, state)
		return craters.filter(func(n): return airfield.get_node(n).visible)
	_check("pist kraterleri hasarla birer birer belirir, yıkılmaz", shown.call(0).is_empty() and shown.call(1) == ["Crater1"]
		and shown.call(2) == ["Crater1", "Crater2"] and shown.call(3) == craters
		and craters.all(func(n): return not airfield.get_node(n).has_meta("fall")), [])
	var order := {}
	for n in names:
		order[n] = int(airfield.get_node(n).get_meta("fall"))
	_check("hasar sırası: uçaklar birer birer, kule ve tank, kapı, en son sığınak", order["Jet1"] == 1 and order["Jet2"] == 2
		and order["Jet3"] == 3 and order["Tower"] == 2 and order["HasDoor"] == 3 and order["Has"] == 4, order)
	TargetModels.apply_state(airfield, 3)
	var door: Node3D = airfield.get_node("HasDoor")
	_check("sığınak kapısı öne, piste doğru yere yatar", door.basis.y.normalized().dot(Vector3.UP) < 0.3
		and door.position.z < (door.get_meta("rest") as Transform3D).origin.z, [door.position, door.basis.y])
	_check("ağır hasarda sığınak ayakta, kule kırık", _cut(_meshes(airfield.get_node("Has"))[0]) >= TargetModels.NO_CUT
		and _cut(_meshes(airfield.get_node("Tower"))[0]) < TargetModels.NO_CUT, [])
	TargetModels.apply_state(airfield, 4)
	_check("devre dışıda sığınak kırık", _cut(_meshes(airfield.get_node("Has"))[0]) < TargetModels.NO_CUT, [])
	airfield.free()


## Deniz üssü (Blender modeli, 2.0 YER-3): kara grupları rıhtımda, iskele ve gemiler "Afloat" içinde; hava savunmalı
## gemide dönen arama radarı; gemiler yan yatar, vinç denize devrilir.
func _naval_tests() -> void:
	var naval: Node3D = TargetModels.build("naval", 44.0)
	var land := ["ContA", "ContB", "Office", "ShedRoof", "Crane", "Shed"]
	var missing := (land + ["Afloat", "Afloat/ShipA", "Afloat/ShipB", "Afloat/ShipA/Dish"]).filter(func(n): return naval.get_node_or_null(n) == null)
	_check("deniz üssünde ambar, ofis, vinç, konteynerler; iskelede iki gemi, hava savunmalı gemide radar", missing.is_empty(), missing)
	var fit := TargetModels._rest_box(naval, naval.get_node("Hull"))
	for n in land:
		fit = fit.merge(TargetModels._rest_box(naval, naval.get_node(n)))
	var sea := TargetModels._rest_box(naval, naval.get_node("Afloat"))
	_check("kara kısmı rıhtıma sığar (88 x 75 birim), iskele ve gemiler denize uzanır", fit.position.x >= -44.0 and fit.size.z <= 74.8
		and fit.position.y > 0.0 and naval.get_node("Hull").get_children().size() > 0 and sea.end.x > 100.0, [fit, sea])
	var afloat: Node3D = naval.get_node("Afloat")
	_check("iskele yıkılmaz, deniz yüzeyi model ekseninde (y 0)", not afloat.has_meta("fall") and is_zero_approx(afloat.position.y), afloat.position)
	var dish: Node3D = naval.find_child("Dish*", true, false)
	_check("dönen radar hava savunmalı gemide (yalnız bir tane)", dish == naval.get_node("Afloat/ShipA/Dish")
		and naval.get_node("Afloat/ShipB").find_child("Dish*", true, false) == null, [])
	var parts := 0
	for n in land + ["Hull", "Afloat"]:
		parts += _meshes(naval.get_node(n)).size()
	_check("aynı malzemeli parçalar birleşir (463 parça → en çok 70 çizim)", parts <= 70, parts)
	var ship_a: Node3D = naval.get_node("Afloat/ShipA")
	var ship_b: Node3D = naval.get_node("Afloat/ShipB")
	_check("hasar sırası: konteynerler, ofis, hava savunmalı gemi ve vinç, en son ikinci gemi ve ambar",
		int(naval.get_node("ContA").get_meta("fall")) == 1 and int(naval.get_node("Office").get_meta("fall")) == 2
		and int(ship_a.get_meta("fall")) == 3 and int(naval.get_node("Crane").get_meta("fall")) == 3
		and int(ship_b.get_meta("fall")) == 4 and int(naval.get_node("Shed").get_meta("fall")) == 4, [])
	TargetModels.apply_state(naval, 3)
	var rest_a: Transform3D = ship_a.get_meta("rest")
	_check("ağır hasarda hava savunmalı gemi yan yatıp batar, radarı durur; ikinci gemi yerinde",
		ship_a.position.y < rest_a.origin.y - 0.5 and absf(ship_a.basis.y.normalized().dot(Vector3.UP)) < 0.98
		and TargetModels.is_fallen(dish, 3) and dish.transform.is_equal_approx(dish.get_meta("rest"))
		and ship_b.transform.is_equal_approx(ship_b.get_meta("rest")), [ship_a.position, rest_a.origin])
	_check("vinç denize (+x) devrilir", naval.get_node("Crane").basis.y.x > 0.5, naval.get_node("Crane").basis.y)
	TargetModels.apply_state(naval, 4)
	_check("devre dışıda ikinci gemi de batar, ambar kırık", ship_b.position.y < (ship_b.get_meta("rest") as Transform3D).origin.y - 0.5
		and _cut(_meshes(naval.get_node("Shed"))[0]) < TargetModels.NO_CUT, [])
	naval.free()


## Köprü (Blender modeli, 2.0 YER-3): üç açıklık sırayla bir ucundan nehre iner; ayaklar ve kenar ayakları yerinde.
func _bridge_tests() -> void:
	var bridge: Node3D = TargetModels.build("bridge", 40.0)
	var names := ["SpanW", "SpanM", "SpanE"]
	var missing := names.filter(func(n): return bridge.get_node_or_null(n) == null)
	_check("köprü modelinde üç açıklık, ayaklar ve kenar ayakları", missing.is_empty() and _meshes(bridge.get_node("Hull")).size() > 0, missing)
	var span := TargetModels._rest_box(bridge, bridge.get_node("SpanW")).merge(TargetModels._rest_box(bridge, bridge.get_node("SpanE")))
	var mid := TargetModels._rest_box(bridge, bridge.get_node("SpanM"))
	_check("açıklıklar eski yerleşimde (~123 birim boy), orta açıklık kafesli (yüksek)", absf(span.size.x - 123.0) < 2.0
		and mid.size.y > 15.0 and absf(mid.get_center().x) < 1.0, [span, mid])
	var piers := TargetModels._rest_box(bridge, bridge.get_node("Hull"))
	_check("ayaklar nehir yatağına iner, kök kıyı yüksekliğinde", piers.position.y < -40.0 and span.end.y > 0.0, piers)
	_check("açıklıklar bir ucundan nehre iner (sag): orta, batı, doğu", names.all(func(n): return bridge.get_node(n).get_meta("collapse") == "sag")
		and int(bridge.get_node("SpanM").get_meta("fall")) == 2 and int(bridge.get_node("SpanW").get_meta("fall")) == 3
		and int(bridge.get_node("SpanE").get_meta("fall")) == 4, [])
	var parts := 0
	for n in names + ["Hull"]:
		parts += _meshes(bridge.get_node(n)).size()
	_check("aynı malzemeli parçalar birleşir (294 parça → en çok 40 çizim)", parts <= 40, parts)
	TargetModels.apply_state(bridge, 2)
	var m: Node3D = bridge.get_node("SpanM")
	_check("orta hasarda orta açıklık nehre iner, yanlar yerinde", absf(m.basis.y.normalized().dot(Vector3.UP)) < 0.98
		and bridge.get_node("SpanW").transform.is_equal_approx(bridge.get_node("SpanW").get_meta("rest")), m.basis)
	bridge.free()


## Devriye gemisi (Blender modeli, 2.0 YER-4): iç içe gruplar, ölçü, su hattı, dönen radar, hasar sırası, batış.
func _patrol_tests() -> void:
	var ship: Node3D = TargetModels.build("ship", 40.0)
	var paths := ["Ship", "Ship/Super", "Ship/Super/Mast", "Ship/Super/Mast/Dish", "Ship/Barrel", "Ship/Shorad", "Ship/Rhib", "Wake"]
	var missing := paths.filter(func(n): return ship.get_node_or_null(n) == null)
	_check("devriye gemisi modelinde gövde, üst yapı, direk, radar, top, hava savunma, bot ve dümen suyu", missing.is_empty(), missing)
	var hull := TargetModels._rest_box(ship, ship.get_node("Ship"))
	_check("32 m gemi görsel boyuta sığar, omurga su altında, direk tepesi ~12 m", absf(hull.size.x - 80.0) < 3.0
		and hull.position.x > -41.0 and hull.end.x < 41.0 and hull.size.z < 18.0 and hull.position.y < -3.0
		and hull.end.y > 28.0 and hull.end.y < 34.0, hull)
	_check("dönen radar direğin tepesindeki 'Dish' (görüntü onu döndürür)",
		ship.find_child("Dish*", true, false) == ship.get_node("Ship/Super/Mast/Dish"), [])
	var order := {"Ship/Super/Mast/Dish": [1, "stop"], "Ship/Shorad": [2, "wreck"], "Ship/Super/Mast": [2, "bend"],
		"Ship/Rhib": [2, "wreck"], "Ship/Super": [3, "cut"], "Ship/Barrel": [3, "bend"], "Ship": [4, "list"]}
	var wrong := order.keys().filter(func(n): return [int(ship.get_node(n).get_meta("fall")), ship.get_node(n).get_meta("collapse")] != order[n])
	_check("hasar sırası: radar durur (1), fırlatıcı, direk ve bot (2), köprü ve namlu (3), gemi batar (4)", wrong.is_empty(), wrong)
	_check("dümen suyu yıkılmaz, köpük ince ve su yüzeyinde", not ship.get_node("Wake").has_meta("fall")
		and TargetModels._rest_box(ship, ship.get_node("Wake")).end.y < 1.0 and TargetModels._rest_box(ship, ship.get_node("Wake")).position.x < -80.0,
		TargetModels._rest_box(ship, ship.get_node("Wake")))
	var parts := _meshes(ship).size()
	_check("aynı malzemeli parçalar birleşir (269 parça → en çok 40 çizim)", parts <= 40, parts)
	TargetModels.apply_state(ship, 2)
	var mast: Node3D = ship.get_node("Ship/Super/Mast")
	_check("orta hasarda direk devrilir, gemi yüzer", absf(mast.basis.y.normalized().dot(Vector3.UP)) < 0.9
		and ship.get_node("Ship").transform.is_equal_approx(ship.get_node("Ship").get_meta("rest")), mast.basis)
	TargetModels.apply_state(ship, 4)
	var hulk: Node3D = ship.get_node("Ship")
	var rest: Transform3D = hulk.get_meta("rest")
	_check("devre dışıda gemi yan yatar ve oturur (2 m), batmaz: köprü katı su üstünde", hulk.position.y < rest.origin.y - 1.0
		and absf(hulk.basis.y.normalized().dot(Vector3.UP)) < 0.97 and absf(float(hulk.get_meta("sink")) - 2.0 * TargetModels.UNIT) < 0.01,
		[hulk.position, hulk.get_meta("sink")])
	ship.free()


## Konvoy (Blender modeli, 2.0 YER-4): dört gerçek ölçülü araç, öncü önde, kamuflaj ve branda, her araç yerinde yanar.
func _convoy_tests() -> void:
	var convoy: Node3D = TargetModels.build("convoy", 30.0)
	var names := ["Lead", "TruckA", "Tanker", "TruckC"]
	var missing := names.filter(func(n): return convoy.get_node_or_null(n) == null)
	_check("konvoy modelinde öncü zırhlı araç, iki yük kamyonu ve tanker", missing.is_empty(), missing)
	var lead := TargetModels._rest_box(convoy, convoy.get_node("Lead"))
	var last := TargetModels._rest_box(convoy, convoy.get_node("TruckC"))
	var all := TargetModels._rest_box(convoy, convoy)
	_check("öncü önde (+x), son kamyon en arkada; konvoy ~32 m, araçlar ~2,5 m geniş", lead.position.x > 20.0 and last.end.x < -20.0
		and absf(all.size.x - 81.0) < 4.0 and all.size.z < 8.0 and all.position.y > -0.5, all)
	var order := {"TruckA": 1, "Tanker": 2, "Lead": 3, "TruckC": 4}
	_check("hasar sırası eskisi gibi: ilk kamyon, tanker, öncü, son kamyon; hepsi yerinde yanar",
		names.all(func(n): return int(convoy.get_node(n).get_meta("fall")) == order[n] and convoy.get_node(n).get_meta("collapse") == "wreck"), [])
	_check("araçlar kamuflajlı, kamyonlarda branda", _has_surface(convoy, TargetModels.CAMO) and _has_surface(convoy.get_node("TruckA"), TargetModels.CANVAS)
		and _has_surface(convoy, TargetModels.RUBBER) and _has_surface(convoy, TargetModels.WINDOW), [])
	TargetModels.apply_state(convoy, 1)
	_check("hafif hasarda yalnız ilk kamyon yanar", not convoy.get_node("TruckA").transform.is_equal_approx(convoy.get_node("TruckA").get_meta("rest"))
		and convoy.get_node("Lead").transform.is_equal_approx(convoy.get_node("Lead").get_meta("rest")), [])
	convoy.free()


## Kamp binaları (Blender modeli, 2.0 YER-5): taban ölçüsü yerleşim kuralıyla aynı, kapı +z, zeminden başlar.
func _camp_tests(barracks: Node3D) -> void:
	var dormitory: Node3D = TargetModels.camp_building("dormitory", 2.5)
	_check("kışla ve yatakhane Blender modelinden (birleşik ağlar)", barracks.get_node_or_null("Hull") != null
		and dormitory.get_node_or_null("Hull") != null and _meshes(barracks).size() <= 16 and _meshes(dormitory).size() <= 16,
		[_meshes(barracks).size(), _meshes(dormitory).size()])
	var wrong := []
	for pair in [[barracks, "barracks", 4.2, 5.2], [dormitory, "dormitory", 6.5, 10.0]]:
		var box := TargetModels._rest_box(pair[0], pair[0])
		var foot: Vector2 = CampLayout.FOOTPRINT[pair[1]] * 2.5
		# Saçak, basamak ve klimalar tabanın biraz dışına taşar; gövde tabana oturur.
		if box.size.x < foot.x or box.size.x > foot.x + 3.0 or box.size.z < foot.y or box.size.z > foot.y + 7.0 \
				or absf(box.position.y) > 0.05 or box.end.y < pair[2] * 2.5 or box.end.y > pair[3] * 2.5 or box.end.z < box.position.z * -1.0:
			wrong.append([pair[1], box])
	_check("taban ölçüsü yerleşimle aynı (kışla 16 x 5,6, yatakhane 13 x 6 m), zeminden başlar, kapı önü +z", wrong.is_empty(), wrong)
	var big: Node3D = TargetModels.camp_building("barracks", 5.0)
	_check("ölçek (model_scale) uygulanır", absf(TargetModels._rest_box(big, big).size.x - TargetModels._rest_box(barracks, barracks).size.x * 2.0) < 0.1, [])
	big.free()
	dormitory.free()


## Asker (Blender modeli, 2.0 YER-5): gövde ve tek bacak ağı; boy ~1,8 m, bacak kalçadan sarkar, ayak tabanı zeminde.
func _soldier_tests() -> void:
	SoldierGroup._body_mesh = null
	SoldierGroup._build_meshes()
	var body: AABB = SoldierGroup._body_mesh.get_aabb()
	var leg: AABB = SoldierGroup._leg_mesh.get_aabb()
	_check("asker Blender modelinden: tek yüzeyli gövde ve bacak (asker başına 3 çizim)",
		SoldierGroup._body_mesh.get_surface_count() == 1 and SoldierGroup._leg_mesh.get_surface_count() == 1,
		[SoldierGroup._body_mesh.get_surface_count(), SoldierGroup._leg_mesh.get_surface_count()])
	_check("boy ~1,8 m (kask dahil), tüfek önde (-z), bacak kalçadan tabana 0,86 m", absf(body.end.y - 1.76) < 0.06
		and body.position.z < -0.8 and absf(leg.end.y) < 0.1 and absf(leg.position.y + 0.86) < 0.03, [body, leg])


## KORKUT-3: kule, namlu ve takip radarı hızla sınırlı döner; hedef yokken namlu bekleme açısına iner; hasar açıyı
## sıfırlamaz; yıkılan parça durur.
func _aim_tests() -> void:
	var korkut: Node3D = TargetModels.build("air_defense", 28.0, "gun")
	var turret: Node3D = korkut.get_node_or_null("TurretA")
	var gun: Node3D = korkut.get_node_or_null("TurretA/GunA")
	var tracker: Node3D = korkut.get_node_or_null("TurretA/TrackerA")
	_check("KORKUT Blender modelinden: gövde, kule, namlu, takip radarı",
		korkut.get_node_or_null("HullA") != null and turret != null and gun != null and tracker != null
		and korkut.find_children("*", "MeshInstance3D", true, false).size() > 20, [])
	var box := TargetModels._rest_box(korkut, korkut)
	_check("KORKUT bataryası: iki silah aracı ve komuta aracı (dönen arama radarı), görsel boyut içinde",
		korkut.get_node_or_null("HullB") != null and korkut.get_node_or_null("TurretB/GunB") != null
		and korkut.get_node_or_null("Hull") != null and korkut.get_node_or_null("Dish") != null
		and absf(box.position.x) < 28.0 and absf(box.end.x) < 28.0 and absf(box.position.z) < 28.0 and absf(box.end.z) < 28.0, box)
	_check("beklerken namlu kalkık, kule önde", is_equal_approx(gun.rotation.x, TargetModels.KORKUT_ELEVATION)
		and is_zero_approx(turret.rotation.y), [gun.rotation.x, turret.rotation.y])

	var point := Vector3(60.0, 50.0, 10.0)   # sağ arkada, yüksekte
	TargetModels.aim(korkut, point, 0, 0.1, true)
	_check("dönüş hızla sınırlı (bir adımda en çok hız × süre)", absf(turret.rotation.y) <= TargetModels.TURRET_RATE * 0.1 + 0.001
		and absf(turret.rotation.y) > 0.1, turret.rotation.y)
	for i in 60:
		TargetModels.aim(korkut, point, 0, 0.1, true)
	var to_root := TargetModels._model_transform(korkut, gun)
	var barrel := (-to_root.basis.z).normalized()
	var wanted := (point - to_root.origin).normalized()
	var tracker_face := (-TargetModels._model_transform(korkut, tracker).basis.z).normalized()
	var other := TargetModels._model_transform(korkut, korkut.get_node("TurretB/GunB"))
	_check("iki aracın namlusu ve takip radarı uçağa bakar", barrel.dot(wanted) > 0.995 and tracker_face.dot(wanted) > 0.99
		and (-other.basis.z).normalized().dot((point - other.origin).normalized()) > 0.995, [barrel, wanted, tracker_face])
	var yaw := turret.rotation.y
	TargetModels.apply_state(korkut, 1)
	_check("hafif hasar nişan açısını sıfırlamaz", is_equal_approx(turret.rotation.y, yaw)
		and absf(gun.rotation.x - float(gun.get_meta("aim_angle"))) < 0.001, [turret.rotation.y, yaw])
	for i in 60:
		TargetModels.aim(korkut, point, 1, 0.1, false)
	_check("hedef yokken kule yerinde kalır, namlu bekleme açısına iner", is_equal_approx(turret.rotation.y, yaw)
		and is_equal_approx(gun.rotation.x, TargetModels.KORKUT_ELEVATION), [turret.rotation.y, gun.rotation.x])
	TargetModels.apply_state(korkut, 2)
	var fallen_gun := gun.transform
	TargetModels.aim(korkut, Vector3(0, 80, -40), 2, 0.1, true)
	_check("yıkılan namlu nişan almaz, kule dönmeyi sürdürür", gun.transform.is_equal_approx(fallen_gun)
		and not is_equal_approx(turret.rotation.y, yaw), [])
	TargetModels.apply_state(korkut, 3)
	var body := TargetModels._body_box(korkut, turret)
	var down_box: AABB = (turret.transform * (TargetModels._rest_to_root(korkut, turret).affine_inverse() * body))
	_check("kopan kule kendi gövdesiyle yere oturur (namlunun ucunda havada durmaz)", absf(down_box.position.y) < 1.5, down_box)
	var sungur: Node3D = TargetModels.build("air_defense", 26.0, "manpads")
	_check("kod çizimi kuleler de aynı hızla döner", sungur.get_node("Turret").get_meta("aim", "") == "yaw", [])
	korkut.free()
	sungur.free()


func _hisar_tests() -> void:
	var hisar: Node3D = TargetModels.build("air_defense", 34.0, "tracked")
	var mast: Node3D = hisar.get_node_or_null("Mast")
	var dish: Node3D = hisar.find_child("Dish", true, false)
	var sensor: Node3D = hisar.get_node_or_null("Mast/Sensor")
	_check("HİSAR A+ Blender modelinden: gövde, iki fırlatıcı, direkte radar ve E/O",
		hisar.get_node_or_null("Hull") != null and hisar.get_node_or_null("LauncherL") != null
		and hisar.get_node_or_null("LauncherR") != null and mast != null and dish != null and dish.get_parent() == mast
		and sensor != null, [])
	var paint := hisar.get_node("Hull").find_children("*", "MeshInstance3D", true, false).filter(
		func(m): return int((m.material_override as ShaderMaterial).get_shader_parameter("surface")) == TargetModels.CAMO)
	_check("HİSAR A+ zeytin yeşili kamuflaj (kendi leke renkleri)", paint.size() == 1
		and (paint[0].material_override as ShaderMaterial).get_shader_parameter("camo_dark").get_luminance() < 0.08, paint.size())
	var point := Vector3(-60.0, 40.0, -30.0)
	for i in 40:
		TargetModels.aim(hisar, point, 0, 0.1, true)
	var eo := TargetModels._model_transform(hisar, sensor)
	var flat := Vector3(point.x - eo.origin.x, 0.0, point.z - eo.origin.z).normalized()
	_check("E/O kutusu uçağa döner", (-eo.basis.z).normalized().dot(flat) > 0.99, [-eo.basis.z, flat])
	var dish_rest := TargetModels._model_transform(hisar, dish)
	TargetModels.apply_state(hisar, 2)
	_check("orta hasarda radar yerinde durur (dönmez)", TargetModels.is_fallen(dish, 2)
		and TargetModels._model_transform(hisar, dish).is_equal_approx(dish_rest), [])
	TargetModels.apply_state(hisar, 3)
	_check("ağır hasarda direk radarla birlikte eğilir, sol fırlatıcı eğilir",
		not TargetModels._model_transform(hisar, dish).is_equal_approx(dish_rest)
		and hisar.get_node("LauncherL").get_meta("collapse") == "bend" and TargetModels.is_fallen(hisar.get_node("LauncherL"), 3)
		and not TargetModels.is_fallen(hisar.get_node("LauncherR"), 3), [])
	hisar.free()

	var moving: Node3D = TargetModels.build("air_defense", 34.0, "tracked")
	var top := TargetModels._model_transform(moving, moving.find_child("Dish", true, false)).origin.y
	TargetModels.deploy(moving, false, 0, 0.1, true)
	var lying := TargetModels._model_transform(moving, moving.get_node("LauncherR")).basis.y.normalized()
	var low := TargetModels._model_transform(moving, moving.find_child("Dish", true, false)).origin.y
	_check("HİSAR A+ toplu: fırlatıcılar öne yatar, direk radarla öne katlanır", lying.dot(Vector3.FORWARD) > 0.99
		and low < top - 4.0, [lying, top, low])
	var folded_sensor: Node3D = moving.get_node("Mast/Sensor")
	for i in 30:
		TargetModels.aim(moving, Vector3(60.0, 50.0, 10.0), 0, 0.1, true)
	_check("katlı direkteki E/O uçağı izlemez, bekleme açısında kalır", is_zero_approx(folded_sensor.rotation.y), folded_sensor.rotation.y)
	moving.free()


func _hisar_o_tests() -> void:
	var truck: Node3D = TargetModels.build("air_defense", 38.0, "vls")
	var launcher: Node3D = truck.get_node_or_null("Launcher")
	var stage2: Node3D = truck.get_node_or_null("MastStage1/MastStage2")
	_check("HİSAR O+ Blender modelinden: kamyon, kanister bloğu, levha, iki kademeli direk, E/O, dört ayak",
		truck.get_node_or_null("Hull") != null and launcher != null and truck.get_node_or_null("Ramp") != null
		and stage2 != null and truck.get_node_or_null("Sensor") != null and truck.get_node_or_null("JackRR") != null, [])
	var dish: Node3D = truck.find_child("Dish*", true, false)
	var box := TargetModels._rest_box(truck, truck)
	_check("HİSAR O+ bataryası: fırlatma aracı ve römorkta dönen radar (çekiciyle), görsel boyut içinde",
		truck.get_node_or_null("HullR") != null and dish != null and dish.name == "DishR" and dish.get_parent() == truck
		and absf(box.position.x) < 38.0 and absf(box.end.x) < 38.0 and absf(box.position.z) < 38.0 and absf(box.end.z) < 38.0, box)
	_check("radar sağ yanda, fırlatıcıyla çakışmaz", TargetModels._rest_box(truck, truck.get_node("HullR")).position.x
		> TargetModels._rest_box(truck, truck.get_node("Hull")).end.x, [])
	var up := TargetModels._model_transform(truck, launcher).basis.y.normalized()
	_check("açık (atış) düzeninde blok dik durur", up.dot(Vector3.UP) > 0.99, up)
	var mast_top := TargetModels._model_transform(truck, stage2).origin.y
	TargetModels.deploy(truck, false, 0, 0.1, true)
	var lying := TargetModels._model_transform(truck, launcher).basis.y.normalized()
	var low_mast := TargetModels._model_transform(truck, stage2).origin.y
	_check("kapalıyken blok kasaya yatar (ucu öne), direk iner", lying.dot(Vector3.FORWARD) > 0.99 and low_mast < mast_top - 2.4 * 2.5 * 1.9,
		[lying, mast_top, low_mast])
	TargetModels.deploy(truck, true, 0, 1.0)
	var t := float(launcher.get_meta("deploy_t"))
	_check("açılma hızla sınırlı: blok bir saniyede yalnız biraz kalkar", t > 0.05 and t < 0.2, t)
	TargetModels.apply_state(truck, 1)
	_check("hafif hasar açılma durumunu sıfırlamaz", is_equal_approx(float(launcher.get_meta("deploy_t")), t)
		and TargetModels._model_transform(truck, launcher).basis.y.normalized().dot(Vector3.UP) < 0.5, [])
	for i in 100:
		TargetModels.deploy(truck, true, 1, 0.1)
	TargetModels.apply_state(truck, 3)
	var fallen := launcher.transform
	TargetModels.deploy(truck, false, 3, 0.1, true)
	_check("yıkılan blok yatmaz, devrik kalır", launcher.transform.is_equal_approx(fallen) and TargetModels.is_fallen(launcher, 3), [])
	_check("radar 2. hasarda kopar", TargetModels.is_fallen(dish, 3) and dish.get_meta("collapse") == "drop"
		and not TargetModels.is_fallen(truck.get_node("HullR"), 3), [])
	truck.free()


## SİPER: fırlatma aracı ve ateş kontrol radarı; açılma (blok, pistonlar, panel), katlı panel dönmez, hasar.
func _siper_tests() -> void:
	var siper: Node3D = TargetModels.build("air_defense", 44.0, "long_range")
	var block: Node3D = siper.get_node_or_null("Launcher")
	var dish: Node3D = siper.find_child("Dish*", true, false)
	var panel: Node3D = siper.get_node_or_null("DishR/AntennaR")
	var box := TargetModels._rest_box(siper, siper)
	_check("SİPER Blender modelinden: fırlatıcı (blok, iki piston, levha, ayaklar) ve dönen panelli radar, görsel boyut içinde",
		siper.get_node_or_null("Hull") != null and block != null and siper.get_node_or_null("RamL") != null
		and siper.get_node_or_null("Ramp") != null and siper.get_node_or_null("JackRR") != null
		and siper.get_node_or_null("HullR") != null and dish != null and dish.name == "DishR" and panel != null
		and siper.get_node_or_null("JackFLR") != null
		and absf(box.position.x) < 44.0 and absf(box.end.x) < 44.0 and absf(box.position.z) < 44.0 and absf(box.end.z) < 44.0, box)
	# Bloğun boyu modelde öne-yukarı (yükseliş SIPER_ELEVATION); düğüm ekseni model eksenidir.
	var along := Vector3(0.0, sin(TargetModels.SIPER_ELEVATION), -cos(TargetModels.SIPER_ELEVATION))
	var length := (TargetModels._model_transform(siper, block).basis * along).normalized()
	_check("atışta blok öne doğru ~55° kalkık", absf(rad_to_deg(asin(length.y)) - 55.0) < 1.0 and length.z < 0.0, length)
	TargetModels.deploy(siper, false, 0, 0.1, true)
	var lying := (TargetModels._model_transform(siper, block).basis * along).normalized()
	var panel_up := (TargetModels._model_transform(siper, panel).basis * Vector3(0.0, cos(0.26), sin(0.26))).normalized()
	_check("toplu düzende blok kasaya öne yatar, panel geriye yatar", lying.dot(Vector3.FORWARD) > 0.99
		and panel_up.dot(Vector3.UP) < 0.05 and absf(panel_up.y) < 0.05, [lying, panel_up])
	_check("katlı panelli radar 'katlı' sayılır (dönmez, dinlenme yönüne döner)", TargetModels.is_folded(dish), [])
	TargetModels.deploy(siper, true, 0, 100.0)
	_check("açılınca radar yeniden döner", not TargetModels.is_folded(dish), [])
	TargetModels.apply_state(siper, 2)
	_check("radar 2. hasarda kopar, blok ayakta", TargetModels.is_fallen(dish, 2) and dish.get_meta("collapse") == "drop"
		and not TargetModels.is_fallen(block, 2), [])
	TargetModels.apply_state(siper, 3)
	var slumped := (TargetModels._model_transform(siper, block).basis * along).normalized()
	_check("3. hasarda pistonlar çöker, blok kasaya yığılır (yükseliş düşer)", TargetModels.is_fallen(block, 3)
		and slumped.dot(Vector3.UP) < 0.35 and slumped.dot(Vector3.FORWARD) > 0.8, slumped)
	siper.free()


## SAMP/T ve THAAD (2.0 YENİ-SAVUNMA-0, kod çizimi): parçalar, görsel boyut, hasar sırası.
func _samp_t_thaad_tests() -> void:
	var samp: Node3D = TargetModels.build("air_defense", 44.0, "samp_t")
	var block: Node3D = samp.get_node_or_null("Launcher")
	var dish: Node3D = samp.find_child("Dish*", true, false)
	var box := TargetModels._rest_box(samp, samp)
	var cans := block.find_children("LauncherCan*", "", true, false).size() if block != null else 0
	_check("SAMP/T Blender modelinden: sekiz kanisterli blok, iki piston, ayaklar ve dönen Arabel anteni, görsel boyut içinde",
		samp.get_node_or_null("Hull") != null and block != null and samp.get_node_or_null("RamL") != null
		and samp.get_node_or_null("JackRR") != null and samp.get_node_or_null("HullR") != null and dish != null
		and dish.name == "DishR" and samp.get_node_or_null("JackFLR") != null
		and absf(box.position.x) < 44.0 and absf(box.end.x) < 44.0 and absf(box.position.z) < 44.0 and absf(box.end.z) < 44.0,
		[cans, box])
	var along := (TargetModels._model_transform(samp, block).basis * Vector3.UP).normalized()
	_check("atışta blok dik", along.dot(Vector3.UP) > 0.99, along)
	TargetModels.deploy(samp, false, 0, 0.1, true)
	var lying := (TargetModels._model_transform(samp, block).basis * Vector3.UP).normalized()
	_check("toplu düzende blok kasaya öne yatar (kanister dipleri arkada)", lying.dot(Vector3.FORWARD) > 0.99, lying)
	TargetModels.deploy(samp, true, 0, 100.0)
	_check("SAMP/T anteni katlı sayılmaz (döner)", not TargetModels.is_folded(dish), [])
	TargetModels.apply_state(samp, 2)
	_check("SAMP/T anteni 2. hasarda kopar, blok ayakta", TargetModels.is_fallen(dish, 2) and dish.get_meta("collapse") == "drop"
		and not TargetModels.is_fallen(block, 2), [])
	TargetModels.apply_state(samp, 3)
	var slumped := (TargetModels._model_transform(samp, block).basis * Vector3.UP).normalized()
	_check("3. hasarda pistonlar çöker, blok öne yığılır", TargetModels.is_fallen(block, 3) and slumped.dot(Vector3.UP) < 0.5
		and slumped.dot(Vector3.FORWARD) > 0.8, slumped)
	samp.free()
	# S-300 PMU1 bataryası (KURALLAR §158): Blender modeli, sekiz araç.
	var s300: Node3D = TargetModels.build("air_defense", 64.0, "s300")
	var s300_units := ["HullA", "HullB", "HullC", "HullD", "TubeA", "TubeB", "TubeC", "TubeD", "HullR", "AntennaR", "HullS", "DishS", "HullK", "HullL", "MastL"]
	_check("S-300: dört fırlatma aracı, angajman radarı, arama radarı, komuta aracı ve direkli alçak irtifa radarı kurulur",
		s300_units.all(func(n): return s300.get_node_or_null(n) != null) and s300.find_children("Hull*", "Node3D", false, false).size() == 8,
		[s300_units.filter(func(n): return s300.get_node_or_null(n) == null), s300.find_children("Hull*", "Node3D", false, false).size()])
	var tube_a := s300.get_node_or_null("TubeA") as Node3D
	var tube_top: Vector3 = tube_a.transform * (tube_a.get_meta("muzzle", Vector3.ZERO) as Vector3) if tube_a != null else Vector3.ZERO
	_check("S-300 füzesi 48N6 biçimindedir, dik çıkar; ağız kanisterlerin tepesindedir",
		str(s300.get_meta("missile", "")) == "48n6" and bool(s300.get_meta("vertical_launch", false)) and tube_top.y > 15.0, tube_top)
	var s300_tubes: Array = ["TubeA", "TubeB", "TubeC", "TubeD"].map(func(n): return s300.get_node(n) as Node3D)
	var s300_radar := s300.get_node("AntennaR") as Node3D
	_check("S-300 dağınık mevzi: radar ortada, fırlatma araçları dört ayrı köşede ve düz sahanın içinde",
		Vector2(s300_radar.position.x, s300_radar.position.z).length() < 30.0
		and s300_tubes.all(func(t): return absf(t.position.x) < 64.0 and absf(t.position.z) < 64.0 and Vector2(t.position.x, t.position.z).length() > 45.0)
		and s300_tubes[0].position.distance_to(s300_tubes[3].position) > 100.0, s300_tubes.map(func(t): return t.position))
	_check("S-300 hasar sırası: arama radarı ve kafes direk 1, angajman anteni 2, kanisterler 2-3, araçlar 3-4",
		int(s300.get_node("DishS").get_meta("fall", -1)) == 1 and int(s300.get_node("MastL").get_meta("fall", -1)) == 1 and int(s300_radar.get_meta("fall", -1)) == 2
		and s300_tubes.all(func(t): return int(t.get_meta("fall", -1)) in [2, 3] and str(t.get_meta("collapse", "")) == "bend")
		and int(s300.get_node("HullR").get_meta("fall", -1)) == 4, null)
	s300.free()
	# Patriot PAC-3 bataryası (KURALLAR §156): Blender modeli, birkaç birim.
	var patriot: Node3D = TargetModels.build("air_defense", 44.0, "patriot")
	var units := ["HullA", "HullB", "HullR", "HullE", "HullP", "HullM", "PackA", "PackB", "AntennaR", "MastM"]
	_check("Patriot: iki fırlatıcı, radar, kontrol istasyonu, güç ünitesi ve anten direği kurulur",
		units.all(func(n): return patriot.get_node_or_null(n) != null), units.filter(func(n): return patriot.get_node_or_null(n) == null))
	var patriot_stages := {}
	for n in ["MastM", "AntennaR", "PackA", "PackB", "HullP", "HullR"]:
		var part := patriot.get_node_or_null(n)
		patriot_stages[n] = int(part.get_meta("fall", -1)) if part != null else -1
	_check("Patriot hasar sırası: direk 1, anten ve A paketi 2, B paketi ve güç 3, araçlar 4",
		patriot_stages == {"MastM": 1, "AntennaR": 2, "PackA": 2, "PackB": 3, "HullP": 3, "HullR": 4}, patriot_stages)
	var pack_a := patriot.get_node_or_null("PackA") as Node3D
	var pack_b := patriot.get_node_or_null("PackB") as Node3D
	_check("Patriot fırlatıcıları radarın iki yanında, kanister renkleri karışık (yeşil PAC-2, bej PAC-3)",
		pack_a != null and pack_b != null and pack_a.position.x < 0.0 and pack_b.position.x > 0.0
		and pack_a.get_node_or_null("Pack_canister") != null and pack_a.get_node_or_null("Pack_paint") != null, [])
	var radar_hull := patriot.get_node("AntennaR") as Node3D
	var apart: float = Vector2(pack_a.position.x - pack_b.position.x, pack_a.position.z - pack_b.position.z).length()
	var spread := [pack_a, pack_b].map(func(p): return Vector2(p.position.x - radar_hull.position.x, p.position.z - radar_hull.position.z).length())
	_check("Patriot dağınık mevzi: radar ortada, rampalar ayrı yerlerde ve düz sahanın içinde",
		Vector2(radar_hull.position.x, radar_hull.position.z).length() < 20.0
		and apart > 70.0 and spread.min() > 35.0 and absf(pack_a.position.z - pack_b.position.z) > 20.0
		and [pack_a, pack_b].all(func(p): return absf(p.position.x) < 42.0 and absf(p.position.z) < 42.0), [apart, spread])
	var mouth: Vector3 = pack_a.transform * (pack_a.get_meta("muzzle", Vector3.ZERO) as Vector3) if pack_a != null else Vector3.ZERO
	_check("Patriot füzesi PAC-3 biçimindedir, kanister ağzı paketin yukarı kalkık ucundadır",
		str(patriot.get_meta("missile", "")) == "pac3" and pack_a != null and mouth.y > pack_a.position.y + 8.0, mouth)
	var panel := patriot.get_node("AntennaR") as Node3D
	var hull := patriot.get_node("HullA") as Node3D
	var parked := hull.transform
	var contact := Vector3(120, 70, 45)
	TargetModels.aim(patriot, contact, 0, 0.1, true)
	_check("Patriot radar kademeli döner", absf(panel.rotation.y) > 0 and absf(panel.rotation.y) <= 0.161, panel.rotation)
	TargetModels.aim(patriot, contact, 0, 6.0, true)
	for part: Node3D in [pack_a, pack_b, panel]:
		var bearing := contact - part.position
		bearing.y = 0
		var facing := part.basis.z.normalized() * (-1.0 if part == panel else 1.0)
		_check("Patriot %s uçağa bakar" % part.name, facing.dot(bearing.normalized()) > 0.999, facing)
	var held := pack_b.transform
	TargetModels.aim(patriot, -contact, 0, 1.0, false)
	_check("Patriot teması kaybedince yönünü korur, römork sabittir",
		held.is_equal_approx(pack_b.transform) and parked.is_equal_approx(hull.transform), [])
	TargetModels.apply_state(patriot, 2)
	var fallen := pack_a.transform
	var down_panel := panel.transform
	TargetModels.aim(patriot, -contact, 2, 1.0, true)
	_check("Patriot ikinci hasarda yalnız B döner", fallen.is_equal_approx(pack_a.transform)
		and down_panel.is_equal_approx(panel.transform) and not held.is_equal_approx(pack_b.transform), [])
	patriot.free()
	var thaad: Node3D = TargetModels.build("thaad", 46.0)
	var packs := thaad.find_children("Pack*", "Node3D", false, false)
	var antenna: Node3D = thaad.get_node_or_null("AntennaR")
	var stages := {}
	for node in _fallers(thaad):
		stages[int(node.get_meta("fall"))] = true
	var tbox := TargetModels._rest_box(thaad, thaad)
	_check("THAAD Blender modelinden: iki fırlatıcı (kalkık paket), AN/TPY-2 anteni, güç ünitesi; hasar 1–4, görsel boyut içinde",
		packs.size() == 2 and antenna != null and thaad.get_node_or_null("HullP") != null and stages.keys().size() == 4
		and thaad.find_child("Dish*", true, false) == null
		and absf(tbox.position.x) < 46.0 and absf(tbox.end.x) < 46.0 and absf(tbox.position.z) < 46.0 and absf(tbox.end.z) < 46.0,
		[packs.size(), stages.keys(), tbox])
	var pack: Node3D = packs[0]
	var raised := (TargetModels._model_transform(thaad, pack).basis * Vector3(0.0, sin(deg_to_rad(110.0)), -cos(deg_to_rad(110.0)))).normalized()
	_check("THAAD paketi dikeyi geçip hafif arkaya yatık (ateş etmez, yönü sabit)", raised.y > 0.9 and raised.z > 0.2, raised)
	# Piston kovanları paketle aynı aşamada kasaya öne yatar (mil paketle kopar): havada kalmaz.
	var rams := thaad.find_children("Ram*", "Node3D", false, false)
	var sleeve := Vector3(0.0, 3.178, 4.616).normalized()   # kovanın dipten paket kulağına doğrultusu (metre)
	var forward := (TargetModels._model_transform(thaad, rams[0]).basis * Vector3.FORWARD).normalized() if rams.size() > 0 else Vector3.ZERO
	var ram_stage := int(rams[0].get_meta("fall", 0)) if rams.size() > 0 else 0
	TargetModels.apply_state(thaad, ram_stage)
	var sleeve_down := (TargetModels._model_transform(thaad, rams[0]).basis * sleeve).normalized() if rams.size() > 0 else Vector3.ZERO
	TargetModels.apply_state(thaad, 0)
	_check("THAAD piston kovanları (4) paketle aynı aşamada öne, kasaya yatık düşer",
		rams.size() == 4 and packs.any(func(n): return int(n.get_meta("fall")) == ram_stage)
		and sleeve_down.y > 0.1 and sleeve_down.y < 0.35 and sleeve_down.dot(forward) > 0.9,
		[rams.size(), ram_stage, sleeve_down, forward])
	TargetModels.apply_state(thaad, 1)
	_check("THAAD anteni 1. hasarda yatar, paketler ayakta", TargetModels.is_fallen(antenna, 1)
		and packs.all(func(n): return not TargetModels.is_fallen(n, 1)), [])
	TargetModels.apply_state(thaad, 4)
	_check("THAAD 4. hasarda bütün parçalar yıkılır", _fallers(thaad).all(func(n): return TargetModels.is_fallen(n, 4)), [])
	thaad.free()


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
