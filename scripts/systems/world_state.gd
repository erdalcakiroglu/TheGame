extends RefCounted
## Kalıcı bölge durumu (KURALLAR §82). Aynı bölgede (`missions.json › worlds`) geçen harekâtlar ortak bir durumu
## paylaşır: tespit edilen hedef tespit edilmiş, vurulan hedef vurulmuş kalır; açılan sis açık kalır.
## Durum kariyer kaydında (`FleetState.worlds`) tutulur: {targets: {kimlik: {hp, visible, ...}}, fog: {...}}.
## Bu dosya yalnız kuraldır; sahne `capture`/`apply` çağırır, gün geçişi `repair_day` çağırır.


const MapLayout := preload("res://scripts/view3d/map_layout.gd")
const MapVariant := preload("res://scripts/view3d/map_variant.gd")
const MapScale := preload("res://scripts/data/map_scale.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const PackageHeights := preload("res://scripts/data/package_heights.gd")
# Paket haritasında yeni mevzi (KURALLAR §137), oyun birimi.
const SITE_RADIUS := 18.0         # mevzinin çevresi karada ve düz olmalı
const SITE_SLOPE := 4.0           # bu çevrede en büyük yükseklik farkı
const RUNWAY_CLEARANCE := 60.0
const BASE_CLEARANCE := 600.0     # oyuncunun ana üssüne en az uzaklık


## Yalnız bağımsız savunmalar geri döner. Arazi sadece dönüş günü hazırlanır.
static func redeploy_day(snapshot: Dictionary, catalog: RefCounted, world_id: String, rules: Dictionary) -> void:
	var world := _region(catalog, world_id)
	var targets: Dictionary = snapshot.get("targets", {})
	var due := []
	for spawn in world.get("air_defense_spawns", []):
		var item: Dictionary = targets.get(spawn.id, {})
		if int(item.get("hp", -1)) != 0:
			continue
		var info: Dictionary = item.get("deployment", {})
		info["days"] = int(info.get("days", 0)) + 1
		item["deployment"] = info
		if info.days >= int(rules.get("defense_return_days", 3)):
			due.append(spawn.id)
	if due.is_empty():
		return
	var settings := ViewSettings.read()
	var map: Dictionary = catalog.get_map(world.map_id)
	var layout: MapLayout = null
	var heights: RefCounted = null
	if map.has("terrain_path"):
		heights = PackageHeights.open(map.terrain_path)
		if heights == null:
			return
	else:
		layout = MapLayout.new()
		layout.setup(MapVariant.map_data(map, settings))
	var sites := world.duplicate(true)
	MapScale.apply_mission(sites, MapScale.of(map))
	sites = MapVariant.mission_data(sites, settings)
	var occupied := {}
	for spawn in sites.object_spawns + sites.air_defense_spawns:
		var info: Dictionary = targets.get(spawn.id, {}).get("deployment", {})
		var shift: Array = info.get("wreck", info.get("offset", [0, 0]))
		occupied[spawn.id] = _point(spawn.position) + _point(shift)
	for spawn in sites.air_defense_spawns:
		if not due.has(spawn.id):
			continue
		var item: Dictionary = targets[spawn.id]
		var origin := _point(spawn.position)
		var route := _point(spawn.patrol.to) - origin if spawn.has("patrol") else Vector2.ZERO
		var previous: Vector2 = occupied[spawn.id]
		# Aynı kayıt aynı mevziyi üretir. Uygun alan yoksa ertesi gün tekrar denenir.
		var phase := float(hash([spawn.id, previous, item.deployment.days]) % 360) * PI / 180.0
		for i in 48:
			var candidate := previous + Vector2.from_angle(phase + i * 2.4) * (120 + i % 4 * 40)
			var clear := _clear_route(layout, candidate, route, occupied, spawn.id) if layout != null \
					else _clear_site(heights, map, candidate, occupied, spawn.id)
			if not clear:
				continue
			var offset := candidate - origin
			item["deployment"] = {"offset": [offset.x, offset.y]}
			item["hp"] = int(catalog.get_air_defense(spawn.defense_id)["max_hp"])
			item["visible"] = false
			item["sensor_damage"] = 0
			item["launcher_damage"] = 0
			occupied[spawn.id] = candidate
			break


## Bölgenin doğuş listeleri: çekirdek bölge kaydı ya da paket harekâtının görevi (§115, §123).
static func _region(catalog: RefCounted, world_id: String) -> Dictionary:
	var world: Dictionary = catalog.get_world(world_id)
	if not world.is_empty():
		return world
	for mission in catalog.get_all_missions():
		if str(mission.get("world_id", "")) == world_id:
			return mission
	return {}


## Paket haritasında savunma mevzisi: düz kara; üs sahalarının dışında, pistlerden, ana üsten ve diğer hedeflerden uzak.
static func _clear_site(heights: RefCounted, map: Dictionary, at: Vector2, occupied: Dictionary, id: String) -> bool:
	var low := INF
	var high := -INF
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			var level: float = heights.height(at + Vector2(x, y) * SITE_RADIUS)
			low = minf(low, level)
			high = maxf(high, level)
	if low <= 0.5 or high - low > SITE_SLOPE:
		return false
	if map.get("has_base", false) and at.distance_to(_point(map.spawn_points[0].position)) < BASE_CLEARANCE:
		return false
	for site: Dictionary in map.get("air_bases", []):
		for runway: Dictionary in site.runways:
			if Geometry2D.get_closest_point_to_segment(at, _point(runway.from), _point(runway.to)).distance_to(at) < RUNWAY_CLEARANCE:
				return false
	if inside_base(map, at):
		return false
	for other in occupied:
		if other != id and at.distance_to(occupied[other]) < 90:
			return false
	return true


## Nokta (mevzi yarıçapıyla) bir hava üssünün çit içinde ya da deniz üssünün beton sahasında mı.
static func inside_base(map: Dictionary, at: Vector2) -> bool:
	for site: Dictionary in map.get("air_bases", []):
		for area: Dictionary in site.get("clear", []):
			var polygon := PackedVector2Array(area.points.map(func(p: Array) -> Vector2: return _point(p)))
			for side in [Vector2.ZERO, Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				if Geometry2D.is_point_in_polygon(at + side * SITE_RADIUS, polygon):
					return true
	for site: Dictionary in map.get("naval_bases", []):
		for yard: Array in site.get("yards", []):
			if Rect2(yard[0], yard[1], yard[2] - yard[0], yard[3] - yard[1]).grow(SITE_RADIUS).has_point(at):
				return true
	return false


static func _point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


static func _clear_route(layout: MapLayout, at: Vector2, route: Vector2, occupied: Dictionary, id: String) -> bool:
	var steps := ceili(route.length() / 25.0)
	for i in steps + 1:
		var point := at + route * (float(i) / maxi(1, steps))
		if not layout.can_deploy(point, 18):
			return false
		for other in occupied:
			if other != id and point.distance_to(occupied[other]) < 90:
				return false
	return true


## Sahnedeki nesnelerden ve sisten bölge durumu üretir.
static func capture(objects: Array, fog: RefCounted) -> Dictionary:
	var targets := {}
	for obj in objects:
		targets[obj.instance_id] = obj.to_world()
	return {"targets": targets, "fog": pack_fog(fog.to_save())}


## Bölge durumunu yeni kurulmuş sahneye yazar. Kayıtta olmayan (sonradan eklenen) nesne dokunulmadan kalır;
## ızgarası uymayan sis (harita değişmiş) atlanır. `confirmed`: tespiti kesin olan hedef kimlikleri (`confirmed_ids`).
static func apply(snapshot: Dictionary, objects: Array, fog: RefCounted, confirmed: Array = []) -> void:
	var targets: Dictionary = snapshot.get("targets", {})
	var fog_data: Dictionary = unpack_fog(snapshot.get("fog", {}))
	if not fog_data.is_empty():
		fog.from_save(fog_data)
	for obj in objects:
		if typeof(targets.get(obj.instance_id)) == TYPE_DICTIONARY:
			obj.from_world(targets[obj.instance_id])
	if not fog.zones_known:
		_close_unknown_zones(objects, fog, confirmed)


## Sis alanlarını yazmayan eski kayıt (KURALLAR §94): bölgeye sonradan eklenen kesimler o kayıtta açık görünür.
## İçinde vurulmuş ya da tespiti kesin hedef olan alan açık kalır; diğerleri kapanır ve içindekiler yeniden aranır.
static func _close_unknown_zones(objects: Array, fog: RefCounted, confirmed: Array) -> void:
	var known: Array = objects.filter(func(o): return o.hp < o.max_hp or confirmed.has(o.instance_id))
	fog.close_zones(fog.get_zones().filter(func(zone):
		return not known.any(func(o): return fog.zone_contains(zone, o.position))))
	for obj in objects:
		if not known.has(obj) and not fog.is_revealed(obj.position):
			obj.visible = false


## Bu bölgede tamamlanmış harekâtların hedefleri: tespit edildikleri kesindir.
static func confirmed_ids(catalog: RefCounted, best_scores: Dictionary, world_id: String) -> Array:
	var ids := []
	for mission in catalog.get_all_missions():
		if str(mission.get("world_id", "")) == world_id and best_scores.has(str(mission["id"])):
			ids.append_array(mission.get("objective_ids", []))
	return ids


## Askıdaki görev kaydından (sahne açılmadan bırakılan görev) bölge durumu üretir.
static func from_mission_save(save_state: Dictionary) -> Dictionary:
	var targets := {}
	var saved: Dictionary = save_state.get("targets", {})
	for id in saved:
		var item: Dictionary = saved[id]
		var entry := {"hp": int(item.get("hp", 0)), "visible": bool(item.get("visible", false))}
		if item.has("deployment"):
			entry["deployment"] = item["deployment"].duplicate(true)
		if item.has("wreck_pose"):
			entry["wreck_pose"] = item.wreck_pose.duplicate()
		for key in ["sensor_damage", "launcher_damage"]:
			if item.has(key):
				entry[key] = int(item[key])
		targets[str(id)] = entry
	return {"targets": targets, "fog": pack_fog(save_state.get("fog", {}))}


## Bölgedeki nesnelerin tam canı: {kimlik: can}. Gemideki savunma gibi ayrıca vurulamayan nesneler yer almaz.
static func max_hps(catalog: RefCounted, world_id: String) -> Dictionary:
	var result := {}
	var world: Dictionary = catalog.get_world(world_id)
	if world.is_empty():   # paket harekâtının kendi bölge kaydı (§115, §123): hedefler görevden okunur
		for mission in catalog.get_all_missions():
			if str(mission.get("world_id", "")) == world_id:
				world = mission
				break
	for spawn in world.get("object_spawns", []):
		result[str(spawn["id"])] = int(catalog.get_ground_target(str(spawn["target_id"])).get("max_hp", 0))
	for spawn in world.get("air_defense_spawns", []):
		result[str(spawn["id"])] = int(catalog.get_air_defense(str(spawn["defense_id"])).get("max_hp", 0))
	return result


## Bir günde onarılan can (KURALLAR §83): tam canın `percent_per_day` yüzdesi; hasar arttıkça `damage_slowdown`
## oranında yavaşlar, en az 1. Tam canlı ya da imha edilmiş (can 0) nesne onarılmaz.
static func daily_repair(hp: int, max_hp: int, rules: Dictionary) -> int:
	if hp <= 0 or hp >= max_hp or max_hp <= 0:
		return 0
	var damage_share := float(max_hp - hp) / float(max_hp)
	var gain := float(max_hp) * float(rules["percent_per_day"]) / 100.0 * (1.0 - float(rules["damage_slowdown"]) * damage_share)
	return mini(max_hp - hp, maxi(1, roundi(gain)))


## Bölgedeki deniz araçları (KURALLAR §183): devriye gemileri ve rıhtımdaki gemi hedefleri.
static func ship_ids(catalog: RefCounted, world_id: String) -> Array:
	var world: Dictionary = catalog.get_world(world_id)
	if world.is_empty():
		for mission in catalog.get_all_missions():
			if str(mission.get("world_id", "")) == world_id:
				world = mission
				break
	var ids := []
	for spawn in world.get("object_spawns", []):
		if str(spawn.get("ship_class", "")) != "" or str(spawn.get("part", "")).get_slice("/", 1) == "ships":
			ids.append(str(spawn["id"]))
	return ids


## Geminin bir günde onarılan canı (§183): tam canın `repair_percent_per_day` yüzdesi, en az 1. Batık onarılmaz.
static func daily_ship_repair(hp: int, max_hp: int, naval: Dictionary) -> int:
	if hp <= 0 or hp >= max_hp or max_hp <= 0:
		return 0
	return mini(max_hp - hp, maxi(1, roundi(float(max_hp) * float(naval["repair_percent_per_day"]) / 100.0)))


## Bölge durumunu bir gün onarır (yerinde değiştirir). Parça hasarı (sensör, rampa) aynı miktarda azalır.
## `ships` ve `naval` verilmişse gemiler kendi kuralıyla (§183) onarılır.
static func repair_day(snapshot: Dictionary, hp_limits: Dictionary, rules: Dictionary, ships: Array = [], naval: Dictionary = {}) -> void:
	var targets: Dictionary = snapshot.get("targets", {})
	for id in targets:
		var item: Dictionary = targets[id]
		var gain := daily_ship_repair(int(item.get("hp", 0)), int(hp_limits.get(id, 0)), naval) if not naval.is_empty() and ships.has(str(id)) \
			else daily_repair(int(item.get("hp", 0)), int(hp_limits.get(id, 0)), rules)
		if gain <= 0:
			continue
		item["hp"] = int(item["hp"]) + gain
		for key in ["sensor_damage", "launcher_damage"]:
			if item.has(key):
				item[key] = maxi(0, int(item[key]) - gain)


## Sis ızgarası kariyer kaydında sıkıştırılmış tutulur (12.000 birimlik haritada 250.000 kare).
static func pack_fog(fog_save: Dictionary) -> Dictionary:
	if not fog_save.has("cells"):
		return {}
	var raw := Marshalls.base64_to_raw(str(fog_save["cells"]))
	var packed := fog_save.duplicate()
	packed["cells"] = Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))
	packed["raw_size"] = raw.size()
	return packed


static func unpack_fog(packed: Dictionary) -> Dictionary:
	if not packed.has("cells") or not packed.has("raw_size"):
		return {}
	var raw := Marshalls.base64_to_raw(str(packed["cells"])).decompress(int(packed["raw_size"]), FileAccess.COMPRESSION_GZIP)
	if raw.size() != int(packed["raw_size"]):
		return {}
	var fog_save := packed.duplicate()
	fog_save.erase("raw_size")
	fog_save["cells"] = Marshalls.raw_to_base64(raw)
	return fog_save


## Askıdan bırakma ve normal sonuç aynı bölge ilerlemesini korur.
static func keep_routes(state: RefCounted, world_id: String, mission_id: String, snapshot: Dictionary, route: Dictionary, success: bool) -> void:
	var routes: Dictionary = state.worlds.get(world_id, {}).get("routes", {}).duplicate(true)
	if success:
		routes.erase(mission_id)
	elif not route.is_empty():
		routes[mission_id] = {"counts": route["counts"].duplicate()}
	if not routes.is_empty():
		snapshot["routes"] = routes
	state.worlds[world_id] = snapshot
