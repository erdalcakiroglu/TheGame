extends RefCounted
## Kalıcı üs durumu: üs günü, hangardaki uçaklar, bekleyen teslimatlar, görev geçmişi ve en iyi puanlar.
## Yalnızca veri tutar ve sözlüğe/sözlükten çevirir; dosya işleri SaveService'te, tamir ve kayıp kuralları
## FleetRules sistemindedir.

const SAVE_VERSION := 4         # 2: kredi (0.4); 3: mühimmat deposu ve günlük kredi (2.0 STOK-1); 4: kalıcı bölgeler (KARİYER-2)
const Texts := preload("res://scripts/core/texts.gd")
const MAX_COUNT := 1e12        # kayıttaki sayılar için üst sınır (daha büyüğü bozuk sayılır)

var day := 1
var credits := 0               # kurgusal para (KURALLAR §29)
var next_number := 1          # sıradaki uçağın numarası (kimlikler tekrar kullanılmaz)
var aircraft: Array = []      # {uid, type_id, name, hp, repair_days}
var deliveries: Array = []    # yoldaki uçaklar: {days_left, type_id}
var history: Array = []       # {day, mission_id, success, score, aircraft_uid}
var legacy_level_two := false  # KARİYER-3 geçici finaliyle kazanılan seviye
var best_scores: Dictionary = {}   # mission_id -> puan
var worlds: Dictionary = {}        # kalıcı bölgeler: bölge_id -> {targets, fog} (KURALLAR §82)
var munitions: Dictionary = {}       # depodaki mühimmat: mühimmat_id -> adet (KURALLAR §72)
var munition_deliveries: Array = []  # yoldaki mühimmat paketleri: {days_left, munition_id, count}
## Son gün geçişinde işleyen acil durum (KURALLAR §87): {aircraft: [ad], munition_id}; kaydedilmez, yalnız rapor içindir.
var last_emergency: Dictionary = {}
## Askıdaki göreve anında teslim edilenler (KURALLAR §176): {munitions: {mühimmat_id: adet}, aircraft: [uid]}.
## Görev sürdürülünce hangarına eklenir; görev bitince ya da bırakılınca boşalır.
var mission_supply := {"munitions": {}, "aircraft": []}
var last_daily_credit := ""          # günlük kredinin son verildiği takvim günü (YYYY-AA-GG); "" hiç verilmedi


## Yeni oyun: ayarlardaki sayıda, tam canlı uçakla ve dolu depoyla başlar. Başlangıç kredisi o günün günlük kredisini de
## kapsar: `today` (YYYY-AA-GG) günlük kredinin verildiği gün sayılır (KURALLAR §72).
static func new_game(catalog: RefCounted, today := Time.get_date_string_from_system()) -> RefCounted:
	var state: RefCounted = load("res://scripts/core/fleet_state.gd").new()
	var fleet: Dictionary = catalog.settings["fleet_settings"]
	state.credits = int(catalog.settings["economy_settings"]["starting_credits"])
	state.munitions = starting_stock(catalog)
	state.last_daily_credit = today
	# `starting_aircraft_ids` varsa filo o tiplerden birer uçakla kurulur (KURALLAR §77); yoksa eski kural:
	# `starting_aircraft` adet `aircraft_id`.
	if fleet.has("starting_aircraft_ids"):
		for type_id in fleet["starting_aircraft_ids"]:
			state.add_aircraft(catalog, str(type_id))
		return state
	for i in int(fleet["starting_aircraft"]):
		state.add_aircraft(catalog, str(fleet["aircraft_id"]))
	return state


## Katalogdaki her mühimmatın başlangıç stoğu (`supply.starting_stock`).
static func starting_stock(catalog: RefCounted) -> Dictionary:
	var stock := {}
	for munition in catalog.get_all_munitions():
		stock[str(munition["id"])] = int(munition["supply"]["starting_stock"])
	return stock


## Depodaki adet; bilinmeyen mühimmat 0.
func get_stock(munition_id: String) -> int:
	return int(munitions.get(munition_id, 0))


func add_aircraft(catalog: RefCounted, type_id: String) -> Dictionary:
	var entry := {
		"uid": "ac_%d" % next_number,
		"type_id": type_id,
		"name": Texts.t("fleet.aircraft_name", [next_number]),
		"hp": int(catalog.get_aircraft(type_id)["game_stats"]["hp"]),
		"repair_days": 0,
	}
	next_number += 1
	aircraft.append(entry)
	return entry


## Kimliğe göre uçak kaydı; yoksa boş sözlük.
func get_aircraft(uid: String) -> Dictionary:
	for entry in aircraft:
		if entry["uid"] == uid:
			return entry
	return {}


func to_dict() -> Dictionary:
	return {
		"legacy_level_two": legacy_level_two, "save_version": SAVE_VERSION, "day": day, "credits": credits, "next_number": next_number,
		"aircraft": aircraft.duplicate(true), "deliveries": deliveries.duplicate(true),
		"history": history.duplicate(true), "best_scores": best_scores.duplicate(), "worlds": worlds.duplicate(true),
		"munitions": munitions.duplicate(), "munition_deliveries": munition_deliveries.duplicate(true),
		"last_daily_credit": last_daily_credit, "mission_supply": mission_supply.duplicate(true),
	}


## Kayıt sözlüğünü doğrulayıp yükler. Hata varsa `errors` dolar ve null döner (sessiz düzeltme yapılmaz).
static func from_dict(data: Variant, catalog: RefCounted, errors: PackedStringArray) -> RefCounted:
	if typeof(data) != TYPE_DICTIONARY:
		errors.append("save root must be an object")
		return null
	var version := int(data["save_version"]) if _is_count(data.get("save_version")) else 0
	if version < 1 or version > SAVE_VERSION:
		errors.append("unsupported save version: %s" % data.get("save_version"))
		return null
	for key in ["day", "next_number"]:
		if not _is_count(data.get(key)) or int(data[key]) < 1:
			errors.append("'%s' must be an integer of 1 or more" % key)
	if version >= 2 and not _is_count(data.get("credits")):
		errors.append("'credits' must be an integer of 0 or more")
	for key in ["aircraft", "deliveries", "history"]:
		if typeof(data.get(key)) != TYPE_ARRAY:
			errors.append("'%s' must be a list" % key)
	if data.has("legacy_level_two") and typeof(data["legacy_level_two"]) != TYPE_BOOL:
		errors.append("'legacy_level_two' must be a boolean")
	if typeof(data.get("best_scores")) != TYPE_DICTIONARY:
		errors.append("'best_scores' must be an object")
	if version >= 3:
		if typeof(data.get("munitions")) != TYPE_DICTIONARY:
			errors.append("'munitions' must be an object")
		if typeof(data.get("munition_deliveries")) != TYPE_ARRAY:
			errors.append("'munition_deliveries' must be a list")
		if typeof(data.get("last_daily_credit")) != TYPE_STRING:
			errors.append("'last_daily_credit' must be a string")
	if not errors.is_empty():
		return null
	var state: RefCounted = load("res://scripts/core/fleet_state.gd").new()
	state.day = int(data["day"])
	state.legacy_level_two = data.get("legacy_level_two", data["best_scores"].has("border_pass_open"))
	# Sürüm 1 kaydında kredi yoktur: başlangıç kredisiyle devam edilir.
	state.credits = int(data["credits"]) if version >= 2 else int(catalog.settings["economy_settings"]["starting_credits"])
	state.next_number = int(data["next_number"])
	var languages: Array = catalog.settings.get("languages", [])
	var seen := {}
	# Uçak kimliği sonradan değişmişse eski kayıttaki kimlik güncel olana çevrilir (KURALLAR §174).
	var renamed: Dictionary = catalog.settings["fleet_settings"].get("legacy_aircraft_ids", {})
	for item in data["aircraft"] + data["deliveries"]:
		if typeof(item) == TYPE_DICTIONARY and typeof(item.get("type_id")) == TYPE_STRING and renamed.has(item["type_id"]):
			item["type_id"] = renamed[item["type_id"]]
	for item in data["aircraft"]:
		if typeof(item) != TYPE_DICTIONARY or typeof(item.get("uid")) != TYPE_STRING or typeof(item.get("name")) != TYPE_STRING \
				or not _is_count(item.get("hp")) or not _is_count(item.get("repair_days")):
			errors.append("corrupt aircraft record: %s" % [item])
		elif catalog.get_aircraft(str(item.get("type_id", ""))).is_empty():
			errors.append("unknown aircraft type: %s" % item.get("type_id"))
		elif seen.has(item["uid"]):
			errors.append("duplicate aircraft id: %s" % item["uid"])
		else:
			seen[item["uid"]] = true
			var max_hp := int(catalog.get_aircraft(item["type_id"])["game_stats"]["hp"])
			if int(item["hp"]) < 1 or int(item["hp"]) > max_hp:
				errors.append("%s: hp must be between 1 and %d" % [item["uid"], max_hp])
			# Tamirde olmayan uçak her zaman tam canlıdır (tipin canı sonradan değişmiş olabilir).
			var hp := max_hp if int(item["repair_days"]) == 0 else int(item["hp"])
			state.aircraft.append({"uid": item["uid"], "type_id": item["type_id"], "name": localized_name(item["name"], languages),
				"hp": hp, "repair_days": int(item["repair_days"])})
	for item in data["deliveries"]:
		if typeof(item) != TYPE_DICTIONARY or not _is_count(item.get("days_left")):
			errors.append("corrupt delivery record: %s" % [item])
		else:
			# 0.5 ve öncesi kayıtta teslimat tipi yoktur: başlangıç tipi sayılır.
			var type_id := str(item.get("type_id", catalog.settings["fleet_settings"]["aircraft_id"]))
			if catalog.get_aircraft(type_id).is_empty():
				errors.append("unknown delivery type: %s" % type_id)
			else:
				state.deliveries.append({"days_left": int(item["days_left"]), "type_id": type_id})
	for item in data["history"]:
		if not _is_history_item(item):
			errors.append("corrupt history record: %s" % [item])
		else:
			var record: Dictionary = item.duplicate()
			if record.has("aircraft_name"):
				record["aircraft_name"] = localized_name(record["aircraft_name"], languages)
			state.history.append(record)
	for mission_id in data["best_scores"]:
		if not _is_count(data["best_scores"][mission_id]):
			errors.append("corrupt best score: %s" % mission_id)
		else:
			state.best_scores[str(mission_id)] = int(data["best_scores"][mission_id])
	# Sürüm 3 öncesi kayıtta depo yoktur: başlangıç stoğuyla devam edilir. Kayıtta olmayan (sonradan eklenen)
	# mühimmat da başlangıç stoğunu alır.
	state.munitions = starting_stock(catalog)
	if version >= 3:
		for munition_id in data["munitions"]:
			if catalog.get_munition(str(munition_id)).is_empty():
				errors.append("unknown munition in depot: %s" % munition_id)
			elif not _is_count(data["munitions"][munition_id]):
				errors.append("corrupt depot count: %s" % munition_id)
			else:
				state.munitions[str(munition_id)] = int(data["munitions"][munition_id])
		for item in data["munition_deliveries"]:
			if typeof(item) != TYPE_DICTIONARY or not _is_count(item.get("days_left")) or not _is_count(item.get("count")) \
					or int(item.get("count", 0)) < 1:
				errors.append("corrupt munition delivery record: %s" % [item])
			elif catalog.get_munition(str(item.get("munition_id", ""))).is_empty():
				errors.append("unknown munition delivery: %s" % item.get("munition_id"))
			else:
				state.munition_deliveries.append({"days_left": int(item["days_left"]), "munition_id": str(item["munition_id"]),
					"count": int(item["count"])})
		state.last_daily_credit = str(data["last_daily_credit"])
	# Askıdaki göreve teslim edilenler (KURALLAR §176); eski kayıtta yoktur.
	var supply: Variant = data.get("mission_supply", {})
	if typeof(supply) != TYPE_DICTIONARY or typeof(supply.get("munitions", {})) != TYPE_DICTIONARY or typeof(supply.get("aircraft", [])) != TYPE_ARRAY:
		errors.append("'mission_supply' must be an object with 'munitions' and 'aircraft'")
	else:
		for munition_id in supply.get("munitions", {}):
			if catalog.get_munition(str(munition_id)).is_empty() or not _is_count(supply["munitions"][munition_id]):
				errors.append("corrupt mission supply: %s" % munition_id)
			else:
				state.mission_supply["munitions"][str(munition_id)] = int(supply["munitions"][munition_id])
		for uid in supply.get("aircraft", []):
			state.mission_supply["aircraft"].append(str(uid))
	# Kalıcı bölgeler (KURALLAR §82); sürüm 4 öncesi kayıtta yoktur: bölgeler baştan başlar.
	var saved_worlds: Variant = data.get("worlds", {})
	if typeof(saved_worlds) != TYPE_DICTIONARY:
		errors.append("'worlds' must be an object")
	else:
		for world_id in saved_worlds:
			var world: Variant = saved_worlds[world_id]
			if typeof(world) != TYPE_DICTIONARY or not _valid_routes(world.get("routes", {})) or typeof(world.get("targets")) != TYPE_DICTIONARY \
					or (world["targets"] as Dictionary).values().any(func(t): return not _valid_target(t)):
				errors.append("corrupt world record: %s" % world_id)
			else:
				state.worlds[str(world_id)] = (world as Dictionary).duplicate(true)
	return state if errors.is_empty() else null


## Otomatik verilen uçak adı (ör. "İHA-07" / "UAV-07") seçili dilde yazılır: ad, dillerden birinin
## `fleet.aircraft_name` kalıbına uyuyorsa numarası korunup seçili dilin kalıbıyla yeniden üretilir; uymuyorsa aynen kalır.
static func localized_name(aircraft_name: String, languages: Array) -> String:
	var templates := Texts.in_languages("fleet.aircraft_name", languages)
	for id in templates:
		var template: String = templates[id]
		var start := template.find("%")
		var end := template.find("d", start)
		if start < 0 or end < 0:
			continue
		var prefix := template.left(start)
		var suffix := template.substr(end + 1)
		if aircraft_name.length() <= prefix.length() + suffix.length() or not aircraft_name.begins_with(prefix) or not aircraft_name.ends_with(suffix):
			continue
		var number := aircraft_name.substr(prefix.length(), aircraft_name.length() - prefix.length() - suffix.length())
		if number.is_valid_int() and int(number) >= 0 and Texts.has_key("fleet.aircraft_name"):
			return Texts.t("fleet.aircraft_name", [int(number)])
	return aircraft_name


## Eski kayıtlarda mevzi ve bekleme bilgisi bulunmaz.
static func _valid_target(target: Variant) -> bool:
	if typeof(target) != TYPE_DICTIONARY or not _is_count(target.get("hp")):
		return false
	if target.has("wreck_pose"):
		var pose: Variant = target.wreck_pose
		if typeof(pose) != TYPE_ARRAY or pose.size() != 3:
			return false
		for component in pose:
			if typeof(component) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(component)):
				return false
	var info: Variant = target.get("deployment", {})
	if typeof(info) != TYPE_DICTIONARY or not _is_count(info.get("days", 0)):
		return false
	for key in ["offset", "wreck"]:
		if not info.has(key):
			continue
		var pair: Variant = info[key]
		if typeof(pair) != TYPE_ARRAY or pair.size() != 2:
			return false
		for value in pair:
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
				return false
	return true


static func _valid_routes(routes: Variant) -> bool:
	if typeof(routes) != TYPE_DICTIONARY:
		return false
	for route in routes.values():
		if typeof(route) != TYPE_DICTIONARY or typeof(route.get("counts")) != TYPE_DICTIONARY:
			return false
		for n in route.counts.values():
			if not _is_count(n):
				return false
	return true


## Geçmiş satırında bulunan alanların türü doğru mu? (Eski kayıtlarda bazı alanlar yoktur.)
static func _is_history_item(item: Variant) -> bool:
	if typeof(item) != TYPE_DICTIONARY:
		return false
	if item.has("credit_delta"):
		var delta: Variant = item["credit_delta"]
		if typeof(delta) not in [TYPE_INT, TYPE_FLOAT] or not _is_count(abs(delta)):
			return false
	for key in ["day", "score", "elapsed"]:
		if item.has(key) and not _is_count(item[key]):
			return false
	for key in ["mission_id", "aircraft_uid", "aircraft_name"]:
		if item.has(key) and typeof(item[key]) != TYPE_STRING:
			return false
	return typeof(item.get("success", false)) == TYPE_BOOL


## JSON sayıları kesirli okunur; 0 veya büyük tam sayı mı?
static func _is_count(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and float(value) >= 0.0 and float(value) <= MAX_COUNT 		and float(value) == floorf(float(value))
