extends Node3D
## Yollardaki kamyon, tanker, zırhlı araç ve yürüyen askerler (KURALLAR §91). Yalnızca görünümdür: vurulamaz, oyun
## kuralını etkilemez, kaydedilmez. Yerleşim harita seed'inden türetilen ayrı bir akıştan gelir (oyun zarlarına dokunmaz).
## Araçlar sağdan gider, yol ağzında yeni yol seçer, çıkmazda ve yıkık köprüde geri döner. Yakına patlama düşünce araçlar
## hızlanır, askerler yoldan çıkıp yere yatar. Keşfedilmemiş (sisli) yerdekiler görünmez.

const UnitMeshes := preload("res://scripts/view3d/unit_meshes.gd")
const RoadPlanner := preload("res://scripts/view3d/road_planner.gd")
const SoldierGroup := preload("res://scripts/view3d/soldier_group.gd")

const AXLE := 7.0          # ön ve arka tekerin ortadan uzaklığı (birim): yokuşta eğim
const TURN_PATH := 12.0    # aracın yeni yöne dönerken aldığı yol (birim)
const TURN_SECONDS := 2.5  # çıkmazda geri dönüş
const STAND_OFF := 18.0    # çıkmazın ucuna kala durulan uzaklık: araç kapıya, kulübeye girmez
const PULL_OVER := 95.0    # konvoy bu kadar yakındayken taşıt kenara çekilir (birim)
const HIP := 0.86          # askerin kalça yüksekliği (m)

var vehicles: Array = []   # {node, edge, dir, at, speed, turn (gösterilen yön açısı), wait, alarm, lost}
var walkers: Array = []    # gruplar: {edge, dir, at, side, size, alarm, phase}

var _planner: RefCounted
var _terrain: RefCounted
var _settings: Dictionary
var _rng := RandomNumberGenerator.new()
var _unit := 2.5
var _exits := {}           # düğüm → [yol sırası]: o düğümden çıkılabilen yollar
var _bodies: MultiMesh
var _legs: MultiMesh
var _time := 0.0
var _scale := 1.0          # araç ölçeği (paket haritası, §180); uzunluk sabitleri de bununla çarpılır


func build(planner: RefCounted, terrain: RefCounted, settings: Dictionary, unit: float, seed_value: int, heat: Material = null) -> void:
	_planner = planner
	_terrain = terrain
	_settings = settings
	_unit = unit
	_rng.seed = seed_value
	_scale = float(settings.get("vehicle_scale", 1.0))
	var open: Array = []
	var length := 0.0
	for i in planner.edges.size():
		var edge: Dictionary = planner.edges[i]
		for id in [edge["a"], edge["b"]]:
			if not _exits.has(id):
				_exits[id] = []
			_exits[id].append(i)
		if edge["bridge"] == null and edge["convoy"] == null and not edge.get("tunnel", false) and _length(i) > 60.0:
			open.append(i)
			length += _length(i)
	if open.is_empty():
		return
	var km := length / (1000.0 * unit)
	_add_vehicles(open, length, mini(int(settings["max_vehicles"]), roundi(km * float(settings["vehicles_per_km"]))), heat)
	_add_walkers(open, length, mini(int(settings["max_walker_groups"]), roundi(km * float(settings["walker_groups_per_km"]))), heat)
	for vehicle in vehicles:
		_place_vehicle(vehicle, 0.0)


func _length(index: int) -> float:
	return float(_planner.edges[index]["along"][-1])


## Toplam yol boyunca eşit aralıklı, hafif oynatılmış yer: [yol sırası, uzaklık].
func _spot(open: Array, length: float, share: float) -> Array:
	var left := length * share
	for i in open:
		if left <= _length(i):
			return [i, clampf(left, 10.0, _length(i) - 10.0)]
		left -= _length(i)
	return [open[-1], _length(open[-1]) * 0.5]


func _add_vehicles(open: Array, length: float, count: int, heat: Material) -> void:
	var kinds: Array = _settings["kinds"]
	var total := 0.0
	for kind in kinds:
		total += float(kind["share"])
	for i in count:
		var pick := _rng.randf() * total
		var chosen: Dictionary = kinds[-1]
		for kind in kinds:
			pick -= float(kind["share"])
			if pick <= 0.0:
				chosen = kind
				break
		var spot := _spot(open, length, (i + _rng.randf_range(0.2, 0.8)) / count)
		var mesh := UnitMeshes.mesh(str(chosen["mesh"]))
		if mesh == null:
			return
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_overlay = heat
		node.visibility_range_end = float(_settings["draw_distance"])
		add_child(node)
		var vehicle := {"node": node, "mesh": str(chosen["mesh"]), "edge": spot[0], "dir": 1 if _rng.randf() < 0.5 else -1, "at": spot[1],
			"speed": _rng.randf_range(float(chosen["speed"][0]), float(chosen["speed"][1])), "turn": 0.0, "lane": 0.0, "wait": 0.0, "alarm": 0.0, "lost": false, "near": true}
		vehicle["turn"] = _heading(vehicle).angle()
		vehicle["lane"] = _lane_offset(_planner.edges[spot[0]], position_of(vehicle))
		vehicles.append(vehicle)


func _add_walkers(open: Array, length: float, count: int, heat: Material) -> void:
	var members := 0
	for i in count:
		var spot := _spot(open, length, (i + _rng.randf_range(0.1, 0.9)) / count)
		var size := _rng.randi_range(int(_settings["walkers"][0]), int(_settings["walkers"][1]))
		walkers.append({"edge": spot[0], "dir": 1 if _rng.randf() < 0.5 else -1, "at": spot[1], "side": 1.0 if _rng.randf() < 0.5 else -1.0,
			"size": size, "alarm": 0.0, "out": 0.0, "phase": _rng.randf() * TAU})
		members += size
	SoldierGroup._build_meshes()
	_bodies = _crowd(SoldierGroup._body_mesh, members, heat)
	_legs = _crowd(SoldierGroup._leg_mesh, members * 2, heat)


## Bütün yayalar iki çizim çağrısıyla çizilir (gövdeler ve bacaklar).
func _crowd(mesh: Mesh, count: int, heat: Material) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	multi.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_overlay = heat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var world: float = float(_terrain.size) * _terrain.cell
	instance.custom_aabb = AABB(Vector3(0, -100, 0), Vector3(world, 2000, world))
	add_child(instance)
	return multi


## Patlama: yakındaki araçlar hızlanır, yürüyenler yoldan çıkıp yatar.
func alarm(at: Vector3) -> void:
	var point := Vector2(at.x, at.z)
	var reach := float(_settings["blast_radius"])
	for list in [vehicles, walkers]:
		for item in list:
			if position_of(item).distance_to(point) <= reach:
				item["alarm"] = float(_settings["alarm_seconds"])


## Aracın ya da yürüyen grubun yol ortasındaki konumu.
func position_of(item: Dictionary) -> Vector2:
	return RoadPlanner.sample(_planner.edges[item["edge"]], item["at"])[0]


func _heading(item: Dictionary) -> Vector2:
	return (RoadPlanner.sample(_planner.edges[item["edge"]], item["at"])[2] as Vector2) * float(item["dir"])


## eye: kameranın konumu; uzaktaki yayalar çizilmez. is_revealed: nokta → keşfedildi mi.
func update(game_delta: float, eye: Vector3, is_revealed: Callable) -> void:
	_time += game_delta
	# Çizilmeyecek kadar uzaktaki taşıt yalnız ilerler, yerleştirilmez (işlem süresi).
	var reach := float(_settings["draw_distance"]) * 1.1
	for vehicle in vehicles:
		if vehicle["lost"]:
			continue
		var at := position_of(vehicle)
		var near := at.distance_to(Vector2(eye.x, eye.z)) < reach
		if near and not vehicle["near"]:
			vehicle["turn"] = _heading(vehicle).angle()
			vehicle["lane"] = _lane_offset(_planner.edges[vehicle["edge"]], at)
			_place_vehicle(vehicle, 0.0)
		vehicle["near"] = near
		vehicle["node"].visible = near and not _planner.edges[vehicle["edge"]].get("tunnel", false) and is_revealed.call(at)
	if game_delta > 0.0:
		_drive(game_delta)
		_walk(game_delta)
	_show_walkers(Vector2(eye.x, eye.z), is_revealed)


func _drive(delta: float) -> void:
	var lanes := {}   # yol ve yön → o şeritteki araçlar
	for vehicle in vehicles:
		if vehicle["lost"]:
			continue
		var key: int = int(vehicle["edge"]) * 2 + (1 if vehicle["dir"] > 0 else 0)
		if not lanes.has(key):
			lanes[key] = []
		lanes[key].append(vehicle)
	var gap := float(_settings["gap"])
	for key in lanes:
		for vehicle in lanes[key]:
			_drive_one(vehicle, lanes[key], lanes, gap, delta)


func _drive_one(vehicle: Dictionary, lane: Array, lanes: Dictionary, gap: float, delta: float) -> void:
	var edge: Dictionary = _planner.edges[vehicle["edge"]]
	if edge["bridge"] != null and edge["bridge"].is_disabled:   # köprü yıkılırken üstündeydi
		vehicle["lost"] = true
		vehicle["node"].visible = false
		return
	vehicle["alarm"] = maxf(0.0, vehicle["alarm"] - delta)
	if vehicle["wait"] > 0.0:
		vehicle["wait"] -= delta
		_place_vehicle(vehicle, delta * PI / TURN_SECONDS)
		return
	var step: float = float(vehicle["speed"]) * (1.6 if vehicle["alarm"] > 0.0 else 1.0) * delta
	for other in lane:   # öndekine yaklaşınca yavaşlar
		var ahead: float = (other["at"] - vehicle["at"]) * vehicle["dir"]
		if ahead > 0.0 and ahead < gap + step:
			step = minf(step, maxf(0.0, ahead - gap))
	vehicle["at"] += step * vehicle["dir"]
	var length := _length(vehicle["edge"])
	var node := int(edge["b"] if vehicle["dir"] > 0 else edge["a"])
	var left: float = length - vehicle["at"] if vehicle["dir"] > 0 else vehicle["at"]
	if left <= (STAND_OFF * _scale if _exits[node].size() == 1 else 0.0):
		_turn_into(vehicle, node, lanes)
	_place_vehicle(vehicle, step / (TURN_PATH * _scale))


## Yol ağzı: geldiği yol dışında açık bir yol seçer; yoksa döner.
func _turn_into(vehicle: Dictionary, node: int, lanes: Dictionary) -> void:
	var from := int(vehicle["edge"])
	var options: Array = []
	for index in _exits[node]:
		var edge: Dictionary = _planner.edges[index]
		if index == from or (edge["bridge"] != null and edge["bridge"].is_disabled):
			continue
		# Toprak yol tek şeritlidir: karşıdan gelen varken girilmez.
		var toward := 1 if edge["a"] == node else -1
		if edge["kind"] == "track" and lanes.has(index * 2 + (0 if toward > 0 else 1)):
			continue
		options.append([index, toward])
	if options.is_empty():
		vehicle["at"] = clampf(vehicle["at"], 0.0, _length(from))
		vehicle["dir"] = -int(vehicle["dir"])
		vehicle["wait"] = TURN_SECONDS
		return
	var next: Array = options[_rng.randi_range(0, options.size() - 1)]
	vehicle["edge"] = next[0]
	vehicle["dir"] = next[1]
	if _planner.edges[next[0]].get("tunnel", false):   # tünele giren araç aynı karede gizlenir (bir kare görünmez)
		vehicle["node"].visible = false
	vehicle["at"] = 0.0 if next[1] > 0 else _length(next[0])


## Konvoy yaklaşınca taşıt yolun dışına, sağa çekilir.
func _lane_offset(edge: Dictionary, at: Vector2) -> float:
	var half: float = _planner.half_width(str(edge["kind"]))
	if edge["convoy"] != null and at.distance_to(edge["convoy"].position) < PULL_OVER:
		return half + 3.5
	return half * 0.48 if edge["kind"] in ["main", "motorway", "road"] else 0.0


## turn_limit: gösterilen yönün bu adımda dönebileceği açı (radyan): kavşakta ve dönüşte araç birden dönmez.
func _place_vehicle(vehicle: Dictionary, turn_limit: float) -> void:
	if not vehicle["near"]:
		return
	var edge: Dictionary = _planner.edges[vehicle["edge"]]
	var here := RoadPlanner.sample(edge, vehicle["at"])
	var goal: float = ((here[2] as Vector2) * float(vehicle["dir"])).angle()
	vehicle["turn"] += clampf(angle_difference(vehicle["turn"], goal), -turn_limit, turn_limit)
	var forward := Vector2.from_angle(vehicle["turn"])
	var right := Vector2(-forward.y, forward.x)
	vehicle["lane"] = move_toward(vehicle["lane"], _lane_offset(edge, here[0]), turn_limit * 3.0)
	var at: Vector2 = here[0] + right * float(vehicle["lane"])
	var axle := AXLE * _scale
	var front: float = RoadPlanner.sample(edge, vehicle["at"] + axle * vehicle["dir"])[1]
	var back: float = RoadPlanner.sample(edge, vehicle["at"] - axle * vehicle["dir"])[1]
	var ahead := Vector3(forward.x, (front - back) / (axle * 2.0), forward.y).normalized()
	var side := ahead.cross(Vector3.UP).normalized()
	vehicle["node"].transform = Transform3D(Basis(side, side.cross(ahead), -ahead).scaled(Vector3.ONE * _scale), Vector3(at.x, here[1], at.y))


func _walk(delta: float) -> void:
	var run := float(_settings["run_speed"])
	for group in walkers:
		group["alarm"] = maxf(0.0, group["alarm"] - delta)
		if group["alarm"] > 0.0:
			group["out"] = minf(1.0, group["out"] + delta * run / 16.0)
			continue
		if group["out"] > 0.0:
			group["out"] = maxf(0.0, group["out"] - delta * float(_settings["walk_speed"]) / 16.0)
			continue
		group["at"] += float(_settings["walk_speed"]) * delta * group["dir"]
		if group["at"] <= 8.0 or group["at"] >= _length(group["edge"]) - 8.0:
			group["at"] = clampf(group["at"], 8.0, _length(group["edge"]) - 8.0)
			group["dir"] = -int(group["dir"])


func _show_walkers(eye: Vector2, is_revealed: Callable) -> void:
	if _bodies == null:
		return
	var reach := float(_settings["walker_distance"])
	var shown := 0
	for group in walkers:
		var edge: Dictionary = _planner.edges[group["edge"]]
		var here := RoadPlanner.sample(edge, group["at"])
		if (here[0] as Vector2).distance_to(eye) > reach or not is_revealed.call(here[0]):
			continue
		var out: float = group["out"]
		var hiding: bool = group["alarm"] > 0.0
		var prone := hiding and out >= 1.0
		var moving := not hiding or out < 1.0
		var pace := 11.0 if hiding else 6.5
		var half: float = _planner.half_width(str(edge["kind"]))
		for i in int(group["size"]):
			# İkişerli yürüyüş kolu: yolun kenarında, banketin dışında.
			var row := i / 2
			var spot := RoadPlanner.sample(edge, clampf(group["at"] - group["dir"] * row * 4.5, 0.0, _length(group["edge"])))
			var along: Vector2 = spot[2]
			var outward: Vector2 = Vector2(-along.y, along.x) * float(group["side"])
			var at: Vector2 = spot[0] + outward * (half + 1.5 + (i % 2) * 2.4 + out * (14.0 + i * 2.0))
			var heading: Vector2 = along * float(group["dir"])
			if hiding:
				heading = outward
			elif out > 0.0:
				heading = -outward
			var ground: float = maxf(_terrain.get_surface(at), float(spot[1]) - (half * 0.15 + out * 12.0))
			var tilt := -PI / 2.0 * 0.92 if prone else 0.0
			var basis := Basis.from_euler(Vector3(tilt, atan2(-heading.x, -heading.y), 0.0)).scaled(Vector3.ONE * _unit)
			var body := Transform3D(basis, Vector3(at.x, ground + (0.25 * _unit if prone else 0.0), at.y))
			_bodies.set_instance_transform(shown, body)
			var swing := sin(_time * pace + float(group["phase"]) + i * 1.7) * (0.6 if moving else 0.0)
			for k in 2:
				var leg := Transform3D(Basis(Vector3.RIGHT, swing if k == 0 else -swing), Vector3(-0.11 if k == 0 else 0.11, HIP, 0))
				_legs.set_instance_transform(shown * 2 + k, body * leg)
			shown += 1
	_bodies.visible_instance_count = shown
	_legs.visible_instance_count = shown * 2


func walkers_shown() -> int:
	return _bodies.visible_instance_count if _bodies != null else 0
