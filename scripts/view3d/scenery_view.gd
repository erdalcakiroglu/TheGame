extends Node3D
## Tank ve topçu bataryaları, piyade mevzileri (KURALLAR §93, §161). `target_id` verilmemiş birlik yalnızca görüntüdür;
## verilmişse araçları hedef parçasıdır (§162) ve hasarı `base_part_view.gd` gösterir. Hiçbiri ateş etmez.
## Yerleşim data/missions.json › worlds › scenery, dizilişleri data/view3d.json › scenery içindedir. Sis altındaki batarya
## görünmez.

const UnitMeshes := preload("res://scripts/view3d/unit_meshes.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")
const SitePlan := preload("res://scripts/view3d/site_plan.gd")
const SoldierGroup := preload("res://scripts/view3d/soldier_group.gd")
const Models := preload("res://scripts/view3d/models.gd")
const Packages := preload("res://scripts/data/content_packages.gd")
const ShipModels := preload("res://scripts/view3d/ship_models.gd")


var batteries: Array = []   # {id, kind, position: Vector2, node: Node3D, units: araç sayısı, targets: [GroundObject]}
var parts := {}             # hedef olan birlik kimliği → [MeshInstance3D] (araçlar, vurulma sırasıyla)


## unit: metre başına birim (eski haritada model_scale; gerçek ölçekli haritada tek ölçek kuralı, §204).
## soldier_settings: view3d.json › soldiers; piyade mevzisinde (`soldiers` sayısı verilmiş tür) devriye gezen askerler (§161).
func build(items: Array, terrain: RefCounted, settings: Dictionary, unit: float, heat: Material = null,
		soldier_settings: Dictionary = {}) -> void:
	var tank_units := 0
	var mesh_scale := Vector3.ONE * (unit / TargetModels.UNIT)   # ağlar model ölçeğinde pişmiştir; tek ölçek kuralı (§204)
	for item in items:
		var layout: Dictionary = settings[str(item["kind"])]
		# Tank bataryasının tipi (§165): birlik kaydındaki `tank`; yoksa bataryalar sırayla Leopard, M60, Abrams olur.
		var tank_type := ""
		if layout["units"].any(func(u): return u["mesh"] == "tank"):
			tank_type = str(item.get("tank", Packages.TANK_TYPES[tank_units % Packages.TANK_TYPES.size()]))
			tank_units += 1
		var at := Vector2(item["position"][0], item["position"][1])
		var forward := SitePlan.facing(float(item["facing_deg"]))
		var right := Vector2(-forward.y, forward.x)
		var holder := Node3D.new()
		holder.name = str(item["id"])
		holder.position = Vector3(at.x, 0.0, at.y)
		add_child(holder)
		if str(item["kind"]) == "bridge":
			_bridge(item, holder, terrain, layout, float(settings["draw_distance"]))
		var groups := {}   # ağ → [Transform3D]
		var names := {}
		for spec in layout["units"]:
			var offset := Vector2(spec["at"][0], spec["at"][1]) * unit   # sağa, öne (metre)
			var point := right * offset.x + forward * offset.y
			var yaw := atan2(-forward.x, -forward.y) - deg_to_rad(float(spec.get("yaw_deg", 0.0)))
			var mesh_kind := "tank_" + tank_type if spec["mesh"] == "tank" else str(spec["mesh"])
			var mesh := UnitMeshes.mesh(mesh_kind, deg_to_rad(float(spec.get("gun_deg", 0.0))), deg_to_rad(float(spec.get("turret_deg", 0.0))))
			if mesh == null:
				continue
			# Hedef parçası kendi düğümü olur: bataryada her tank ya da obüs (§166), piyade mevziinde zırhlı araçlar (§162).
			if item.has("target_id") and str(spec["mesh"]) == str(Packages.UNIT_VEHICLES.get(str(item["kind"]), "armored")):
				var vehicle := MeshInstance3D.new()
				vehicle.mesh = mesh
				vehicle.transform = _on_ground(terrain, at + point, yaw, Vector3(point.x, 0, point.y)).scaled_local(mesh_scale)
				vehicle.material_overlay = heat
				vehicle.visibility_range_end = float(settings["draw_distance"])
				holder.add_child(vehicle)
				if not parts.has(str(item["id"])):
					parts[str(item["id"])] = []
				parts[str(item["id"])].append(vehicle)
				continue
			if not groups.has(mesh):
				groups[mesh] = []
				names[mesh] = spec["mesh"]
			groups[mesh].append(_on_ground(terrain, at + point, yaw, Vector3(point.x, 0, point.y)).scaled_local(mesh_scale))
		for mesh in groups:
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = mesh
			multi.instance_count = groups[mesh].size()
			for i in groups[mesh].size():
				multi.set_instance_transform(i, groups[mesh][i])
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = multi
			if not ["berm", "net", "crates"].has(str(names[mesh])):   # termal görüntüde yalnız araçlar sıcaktır
				instance.material_overlay = heat
			instance.visibility_range_end = float(settings["draw_distance"])
			holder.add_child(instance)
		var soldiers: Node3D = null
		if int(layout.get("soldiers", 0)) > 0 and not soldier_settings.is_empty():
			soldiers = SoldierGroup.new()
			holder.add_child(soldiers)
			soldiers.setup(terrain, float(layout["soldier_ring"]), int(layout["soldiers"]), soldier_settings, unit)
		var gunner: Node3D = null
		if layout.has("gunner") and item.has("target_id"):   # omuzdan füze nişancısı (§163): hedef olan mevzide
			var spot := Vector2(layout["gunner"]["at"][0], layout["gunner"]["at"][1]) * unit
			var away := right * spot.x + forward * spot.y
			gunner = _gunner(layout["gunner"], heat)
			gunner.scale = Vector3.ONE * unit
			gunner.position = Vector3(away.x, terrain.get_surface(at + away), away.y)
			gunner.rotation.y = atan2(-forward.x, -forward.y)
			holder.add_child(gunner)
		batteries.append({"id": str(item["id"]), "kind": str(item["kind"]), "position": at, "node": holder, "soldiers": soldiers, "targets": [],
			"gunner": gunner, "tank": tank_type,
			"units": layout["units"].filter(func(u): return ["tank", "howitzer"].has(u["mesh"])).size()})


## Yol köprüsü (KURALLAR §171): yolun vadi geçişinde üç açıklıklı köprü. Tabliye iki yakanın kotunu düz bağlar, ayaklar
## araziye iner. Açıklıklar hedef parçasıdır (önce orta, sonra iki yan): hasar aldıkça bir ucundan vadiye inerler.
## Ölçüler view3d.json › scenery › bridge (birim). Köprünün önü (−z) `facing_deg` yönüdür.
func _bridge(item: Dictionary, holder: Node3D, terrain: RefCounted, look: Dictionary, draw: float) -> void:
	var at := Vector2(item["position"][0], item["position"][1])
	var forward := SitePlan.facing(float(item["facing_deg"]))
	var span := float(item.get("span", look["span"]))
	var width := float(look["width"])
	var from := at - forward * span * 0.5
	var to := at + forward * span * 0.5
	var a := Vector3(from.x, terrain.get_surface(from) + float(look["lift"]), from.y)
	var b := Vector3(to.x, terrain.get_surface(to) + float(look["lift"]), to.y)
	holder.position = (a + b) * 0.5
	holder.basis = Basis.looking_at((b - a).normalized(), Vector3.UP)
	var concrete := ShipModels._shared(Color("9a968c"), 0.9)
	var asphalt := ShipModels._shared(Color("2f3133"), 0.95)
	var paint := ShipModels._shared(Color("dcdcd2"), 0.8)
	var steel := ShipModels._shared(Color("5d6a70"), 0.55, 0.5)
	var piece := (b - a).length() / 3.0
	var tilt := deg_to_rad(float(look["collapse_deg"]))
	var wide := width / 6.4   # boya ve bariyer tabliyeyle orantılı: geniş köprüde çizgiler incelmez (§192)
	var spans: Array = []
	for k in [1, 0, 2]:   # vurulma sırası: orta, başlangıç yakası, öbür yaka
		var node := Node3D.new()
		node.name = "Span%d" % k
		node.position = Vector3(0, 0, (1 - k) * piece)
		holder.add_child(node)
		for side in [-1.0, 1.0]:
			Models.part(node, Models.box(Vector3(0.5, 0.7, piece)), Vector3(side * width * 0.28, -0.65, 0), concrete)
			Models.part(node, Models.box(Vector3(0.2, 0.5, piece)), Vector3(side * (width * 0.5 - 0.1), 0.25, 0), concrete)
			Models.part(node, Models.box(Vector3(0.12 * wide, 0.02, piece)), Vector3(side * (width * 0.5 - 0.75 * wide), 0.06, 0), paint)
		Models.part(node, Models.box(Vector3(width, 0.3, piece)), Vector3(0, -0.15, 0), concrete)
		Models.part(node, Models.box(Vector3(width - 0.9, 0.05, piece)), Vector3(0, 0.02, 0), asphalt)
		# Otoban düzeni (§172): ortada beton bariyer, iki yanında sürekli çizgi, her yönde kesikli şerit çizgisi.
		Models.part(node, Models.box(Vector3(0.3 * wide, 0.32, piece)), Vector3(0, 0.2, 0), concrete)
		for side in [-1.0, 1.0]:
			Models.part(node, Models.box(Vector3(0.1 * wide, 0.02, piece)), Vector3(side * 0.4 * wide, 0.06, 0), paint)
			for n in int(piece / (6.0 * wide)):
				Models.part(node, Models.box(Vector3(0.1 * wide, 0.02, 2.4 * wide)), Vector3(side * width * 0.22, 0.06, -piece * 0.5 + (1.2 + n * 6.0) * wide), paint)
		if k == 1:
			_truss(node, width, piece, float(look["truss_height"]), steel)
		ShipModels._merge(node)
		node.set_meta("ruin_tilt", tilt if k != 0 else -tilt)   # yan açıklığın ortaya bakan ucu iner
		node.set_meta("ruin_half", piece * 0.5)
		spans.append(node)
	# Ayaklar ve kenar ayakları hedef parçası değildir: açıklık inse de yerinde kalır.
	var piers := Node3D.new()
	piers.name = "Piers"
	holder.add_child(piers)
	for z in [-piece * 0.5, piece * 0.5]:
		var foot: Vector3 = holder.transform * Vector3(0, 0, z)
		var tall := maxf(foot.y - 1.5 - terrain.get_surface(Vector2(foot.x, foot.z)) + 1.0, 1.0)
		Models.part(piers, Models.box(Vector3(width * 0.9, 0.5, 0.9)), Vector3(0, -1.25, z), concrete)
		for side in [-1.0, 1.0]:
			Models.part(piers, Models.cylinder(0.45, 0.6, tall, 10), Vector3(side * width * 0.28, -1.5 - tall * 0.5, z), concrete)
	for z in [-piece * 1.5, piece * 1.5]:
		Models.part(piers, Models.box(Vector3(width + 0.8, 2.6, 1.8)), Vector3(0, -1.3, z + signf(z) * 0.7), concrete)
	ShipModels._merge(piers)
	for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = draw
	if item.has("target_id"):
		parts[str(item["id"])] = spans


## Orta açıklığın çelik kafesi: iki yanda üst başlık, dikmeler, çaprazlar ve üst bağlar.
static func _truss(node: Node3D, width: float, length: float, height: float, steel: Material) -> void:
	const PANELS := 6
	var panel := length / PANELS
	var slant := Vector2(panel, height).length()
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 0.3)
		Models.part(node, Models.box(Vector3(0.26, 0.26, length)), Vector3(x, height, 0), steel)
		for i in PANELS + 1:
			var z: float = -length * 0.5 + i * panel
			Models.part(node, Models.box(Vector3(0.2, height, 0.2)), Vector3(x, height * 0.5, z), steel)
			if i < PANELS:
				var lean: float = atan2(panel, height) * (1.0 if i % 2 == 0 else -1.0)
				Models.part(node, Models.box(Vector3(0.16, slant, 0.16)), Vector3(x, height * 0.5, z + panel * 0.5), steel, Vector3(lean, 0, 0))
	for i in PANELS + 1:
		Models.part(node, Models.box(Vector3(width - 0.6, 0.16, 0.16)), Vector3(0, height, -length * 0.5 + i * panel), steel)


## Araç bulunduğu yerin eğimine yatar.
static func _on_ground(terrain: RefCounted, at: Vector2, yaw: float, local: Vector3) -> Transform3D:
	const REACH := 7.0
	var h: float = terrain.get_surface(at)
	var dx: float = terrain.get_surface(at + Vector2(REACH, 0)) - terrain.get_surface(at - Vector2(REACH, 0))
	var dz: float = terrain.get_surface(at + Vector2(0, REACH)) - terrain.get_surface(at - Vector2(0, REACH))
	var up := Vector3(-dx, REACH * 2.0, -dz).normalized()
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := forward.cross(up).normalized()
	return Transform3D(Basis(right, up, right.cross(up)), Vector3(local.x, h, local.z))


## Omzunda fırlatıcıyla ayakta duran nişancı (metre ölçüsünde; düğüm `unit` ile ölçeklenir). Önü −z. Fırlatıcı
## "Tube" düğümündedir; ucu `tube_tip` metasında. Ölçüler view3d.json › scenery › … › gunner.
static func _gunner(spec: Dictionary, heat: Material) -> Node3D:
	var node := Node3D.new()
	node.name = "Gunner"
	SoldierGroup._build_meshes()   # öteki askerlerle aynı model: gövde ve iki bacak
	var body := MeshInstance3D.new()
	body.mesh = SoldierGroup._body_mesh
	node.add_child(body)
	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		leg.mesh = SoldierGroup._leg_mesh
		leg.position = Vector3(side * 0.11, 0.86, 0)
		node.add_child(leg)
	var metal := Models.material(Color.html(str(spec["tube_color"])), 0.6, 0.3)
	var tall := float(spec["height"])
	var tube := Node3D.new()
	tube.name = "Tube"
	tube.position = Vector3(0.24, tall * 0.86, 0)
	tube.rotation.x = deg_to_rad(float(spec["tube_pitch_deg"]))
	node.add_child(tube)
	var length := float(spec["tube_length"])
	var radius := float(spec["tube_radius"])
	Models.part(tube, Models.cylinder(radius, radius, length, 8), Vector3(0, 0, -length * 0.2), metal, Vector3(PI / 2.0, 0, 0))
	Models.part(tube, Models.box(Vector3(0.12, 0.2, 0.24)), Vector3(0, -0.14, -length * 0.25), metal)   # kabza ve nişangâh kutusu
	tube.set_meta("tube_tip", Vector3(0, 0, -length * 0.7))
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = heat   # asker ve fırlatıcı termalde sıcak
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Tank bataryasının tipi ("m60", "leopard", "abrams"); tank bataryası değilse boş.
func tank_type(id: String) -> String:
	for battery in batteries:
		if battery["id"] == id:
			return str(battery["tank"])
	return ""


## Nişancının fırlatıcı ucu (dünya koordinatı); birlikte nişancı yoksa ya da mevzi susmuşsa null.
func launch_point(id: String) -> Variant:
	for battery in batteries:
		if battery["id"] == id and battery["gunner"] != null and (battery["gunner"] as Node3D).visible:
			var tube: Node3D = battery["gunner"].get_node("Tube")
			return tube.to_global(tube.get_meta("tube_tip"))
	return null


## aircraft_at: uçağın yeri; verilirse nişancılar ona döner.
func update(is_revealed: Callable, game_delta := 0.0, aircraft_at: Variant = null) -> void:
	for battery in batteries:
		var targets: Array = battery["targets"]
		battery["node"].visible = is_revealed.call(battery["position"]) or targets.any(func(t): return t.visible)
		if battery["soldiers"] != null:
			battery["soldiers"].visible = targets.is_empty() or targets.any(func(t): return t.hp > 0)   # imha edilen mevzide asker kalmaz
			if battery["node"].visible and battery["soldiers"].visible:
				battery["soldiers"].update(game_delta)
		var gunner: Node3D = battery["gunner"]
		if gunner != null:   # mevzinin savunması sustuysa (§163) nişancı da yoktur
			gunner.visible = not targets.is_empty() and targets[0].onboard_defense != null and not targets[0].onboard_defense.is_disabled
			if gunner.visible and aircraft_at != null:
				var to: Vector3 = (aircraft_at as Vector3) - gunner.global_position
				var holder: Node3D = battery["node"]
				gunner.rotation.y = atan2(-to.x, -to.z) - holder.rotation.y
			if battery["node"].visible and battery["soldiers"].visible:
				battery["soldiers"].update(game_delta)


## Hedefi birliğe bağlar; araç düğümlerini döndürür (yoksa boş). path: "<kimlik>" ya da "<kimlik>/<araç sırası>".
func bind_target(path: String, target: Node2D) -> Array:
	var id := path.get_slice("/", 0)
	for battery in batteries:
		if battery["id"] == id:
			battery["targets"].append(target)
	var vehicles: Array = parts.get(id, [])
	if path.contains("/"):   # bataryanın tek aracı (§166)
		var index := int(path.get_slice("/", 1))
		return [vehicles[index]] if index < vehicles.size() else []
	return vehicles
