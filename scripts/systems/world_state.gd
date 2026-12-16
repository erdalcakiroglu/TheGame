extends RefCounted
## Kalıcı bölge durumu (KURALLAR §82). Aynı bölgede (`missions.json › worlds`) geçen harekâtlar ortak bir durumu
## paylaşır: tespit edilen hedef tespit edilmiş, vurulan hedef vurulmuş kalır; açılan sis açık kalır.
## Durum kariyer kaydında (`FleetState.worlds`) tutulur: {targets: {kimlik: {hp, visible, ...}}, fog: {...}}.
## Bu dosya yalnız kuraldır; sahne `capture`/`apply` çağırır, gün geçişi `repair_day` çağırır.


## Sahnedeki nesnelerden ve sisten bölge durumu üretir.
static func capture(objects: Array, fog: RefCounted) -> Dictionary:
	var targets := {}
	for obj in objects:
		targets[obj.instance_id] = obj.to_world()
	return {"targets": targets, "fog": pack_fog(fog.to_save())}


## Bölge durumunu yeni kurulmuş sahneye yazar. Kayıtta olmayan (sonradan eklenen) nesne dokunulmadan kalır;
## ızgarası uymayan sis (harita değişmiş) atlanır.
static func apply(snapshot: Dictionary, objects: Array, fog: RefCounted) -> void:
	var targets: Dictionary = snapshot.get("targets", {})
	var fog_data: Dictionary = unpack_fog(snapshot.get("fog", {}))
	if not fog_data.is_empty():
		fog.from_save(fog_data)
	for obj in objects:
		if typeof(targets.get(obj.instance_id)) == TYPE_DICTIONARY:
			obj.from_world(targets[obj.instance_id])


## Askıdaki görev kaydından (sahne açılmadan bırakılan görev) bölge durumu üretir.
static func from_mission_save(save_state: Dictionary) -> Dictionary:
	var targets := {}
	var saved: Dictionary = save_state.get("targets", {})
	for id in saved:
		var item: Dictionary = saved[id]
		var entry := {"hp": int(item.get("hp", 0)), "visible": bool(item.get("visible", false))}
		for key in ["sensor_damage", "launcher_damage"]:
			if item.has(key):
				entry[key] = int(item[key])
		targets[str(id)] = entry
	return {"targets": targets, "fog": pack_fog(save_state.get("fog", {}))}


## Bölgedeki nesnelerin tam canı: {kimlik: can}. Gemideki savunma gibi ayrıca vurulamayan nesneler yer almaz.
static func max_hps(catalog: RefCounted, world_id: String) -> Dictionary:
	var result := {}
	var world: Dictionary = catalog.get_world(world_id)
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


## Bölge durumunu bir gün onarır (yerinde değiştirir). Parça hasarı (sensör, rampa) aynı miktarda azalır.
static func repair_day(snapshot: Dictionary, hp_limits: Dictionary, rules: Dictionary) -> void:
	var targets: Dictionary = snapshot.get("targets", {})
	for id in targets:
		var item: Dictionary = targets[id]
		var gain := daily_repair(int(item.get("hp", 0)), int(hp_limits.get(id, 0)), rules)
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
