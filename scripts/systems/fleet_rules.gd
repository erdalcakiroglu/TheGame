extends RefCounted
## Filo kuralları (KURALLAR §28, §29, §72): görev sonucunun hangara işlenmesi, tamir, kayıp, satın alma, tedarik,
## mühimmat deposu ve günlük kredi. Yalnızca FleetState'i değiştirir; kaydetme çağıranın işidir.

const DifficultyRules := preload("res://scripts/systems/difficulty_rules.gd")
const CareerRules := preload("res://scripts/systems/career_rules.gd")
const WorldState := preload("res://scripts/systems/world_state.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")

const LOSS_REASONS := ["aircraft_lost", "energy_depleted"]   # uçak düştü


## Biten görevi işler. Dönen sözlük: {name, type_id, status: "ok" | "damaged" | "lost", repair_days, delivery_days,
## reward, ammo_cost, repair_cost, credits, munitions_used, munitions_returned, munitions_lost, munitions, munition_delivery}.
## Giderler ödenen tutardır: kredi eksiye düşmez. Mühimmat ödenmez (ammo_cost her zaman 0): kullanılan ve düşen uçakla
## yitirilen depodan düşer, kalan depoya döner (KURALLAR §72). `munitions` görev sonrası depo, `munition_delivery`
## ücretsiz acil paket sipariş edildiyse {munition_id, count, days}. delivery_days yalnızca bu görevden sonra ücretsiz
## acil uçak sipariş edildiyse 0'dan büyüktür. Uçak hangarda yoksa boş sözlük.
static func apply_mission_result(state: RefCounted, result: Dictionary, catalog: RefCounted) -> Dictionary:
	var uid := str(result.get("aircraft_uid", ""))
	var entry: Dictionary = state.get_aircraft(uid)
	if entry.is_empty():
		return {}
	clear_mission_supply(state)   # görev bitti: askıdaki göreve teslim listesi kapanır (KURALLAR §176)
	var rules: Dictionary = catalog.settings["fleet_settings"]
	var outcome := {"name": str(entry["name"]), "type_id": str(entry["type_id"]), "status": "ok", "repair_days": 0, "delivery_days": 0,
		"reward": 0, "ammo_cost": 0, "repair_cost": 0, "credits": 0, "munition_delivery": {}}
	var level_before := CareerRules.level(state, catalog)
	var opening_credits := int(state.credits)
	var record := {"day": state.day, "mission_id": str(result["mission_id"]), "success": bool(result["success"]),
		"score": int(result["score"]), "aircraft_uid": uid, "aircraft_name": str(entry["name"])}
	if result.has("elapsed"):
		record["elapsed"] = int(result["elapsed"])
	state.history.append(record)
	if result["success"]:
		var mission_id := str(result["mission_id"])
		if not state.best_scores.has(mission_id):
			outcome["reward"] = mission_reward(int(result["score"]), catalog,
				DifficultyRules.reward_multiplier(catalog, mission_id, str(result.get("difficulty_id", ""))))
			var goal := DifficultyRules.bonus_goal(catalog.get_mission(mission_id), str(result.get("difficulty_id", "")))
			if not goal.is_empty():
				outcome["bonus"] = DifficultyRules.earned_bonus(goal, result)
				outcome["reward"] += outcome["bonus"]
			state.credits += outcome["reward"]
		state.best_scores[mission_id] = maxi(int(state.best_scores.get(mission_id, 0)), int(result["score"]))
		# Seviye atlama (KURALLAR §86): yeni seviyenin hediye uçağı filoya hemen ve ücretsiz katılır (filo sınırı aranmaz).
		var level_after := CareerRules.level(state, catalog)
		if level_after > level_before:
			var gift_names := []
			for gift in CareerRules.gifts(catalog, level_before, level_after):
				state.add_aircraft(catalog, str(gift))
				gift_names.append(str(catalog.get_aircraft(str(gift)).get("display_name", gift)))
			outcome["level_up"] = {"level": level_after, "gifts": gift_names}
	var lost_aircraft := LOSS_REASONS.has(str(result["reason"]))
	_apply_munitions(state, result, lost_aircraft, outcome)
	outcome["credits"] = state.credits
	# Görev bir üs günü sayılır: önce gün ilerler (diğer tamirler), sonra bu görevin hasarı yazılır.
	advance_day(state, catalog)
	_apply_previous(state, result, catalog, outcome)
	if lost_aircraft:
		state.aircraft.erase(entry)
		outcome["status"] = "lost"
		outcome["delivery_days"] = _order_emergency(state, catalog)
		outcome["munition_delivery"] = _order_emergency_pack(state, catalog)
		outcome["munitions"] = state.munitions.duplicate()
		outcome["emergency"] = state.last_emergency.duplicate(true)
		record["credit_delta"] = state.credits - opening_credits
		return outcome
	var max_hp := int(catalog.get_aircraft(entry["type_id"])["game_stats"]["hp"])
	var damage := max_hp - int(result["aircraft_hp"])
	if damage > 0:
		entry["hp"] = int(result["aircraft_hp"])
		entry["repair_days"] = repair_days(damage, int(rules["repair_hp_per_day"]))
		outcome["status"] = "damaged"
		outcome["repair_days"] = entry["repair_days"]
		outcome["repair_cost"] += _pay(state, damage * int(catalog.settings["economy_settings"]["repair_cost_per_hp"]))
		outcome["credits"] = state.credits
	outcome["delivery_days"] = _order_emergency(state, catalog)
	outcome["munition_delivery"] = _order_emergency_pack(state, catalog)
	outcome["munitions"] = state.munitions.duplicate()
	outcome["emergency"] = state.last_emergency.duplicate(true)
	record["credit_delta"] = state.credits - opening_credits
	return outcome


## Mühimmat muhasebesi (KURALLAR §72): kullanılan (`munitions_used`) ve görev boyunca düşen uçaklarla yitirilen
## (`munitions_lost`; son uçak da düştüyse üstündeki `munitions_left` eklenir) depodan düşer. Dönen uçağın üstündeki
## mühimmat (`munitions_left`) depoda kalır; sonuç için `munitions_returned` olarak yazılır.
static func _apply_munitions(state: RefCounted, result: Dictionary, lost_aircraft: bool, outcome: Dictionary) -> void:
	var used: Dictionary = LoadoutRules.sum_counts(result.get("munitions_used", {}), {})
	var left: Dictionary = LoadoutRules.sum_counts(result.get("munitions_left", {}), {})
	var lost: Dictionary = LoadoutRules.sum_counts(result.get("munitions_lost", {}), left if lost_aircraft else {})
	state.munitions = LoadoutRules.subtract_counts(state.munitions, LoadoutRules.sum_counts(used, lost))
	outcome["munitions_used"] = used
	outcome["munitions_returned"] = {} if lost_aircraft else left
	outcome["munitions_lost"] = lost


## Görev sırasında değiştirilen veya düşen önceki uçaklar (KURALLAR §51): kayıp silinir, hasarlı tamire girer.
static func _apply_previous(state: RefCounted, result: Dictionary, catalog: RefCounted, outcome: Dictionary) -> void:
	outcome["others"] = []
	for previous in result.get("previous_aircraft", []):
		var entry: Dictionary = state.get_aircraft(str(previous["uid"]))
		if entry.is_empty():
			continue
		if previous["lost"]:
			state.aircraft.erase(entry)
			outcome["others"].append({"name": str(entry["name"]), "status": "lost", "repair_days": 0})
			continue
		var damage := int(catalog.get_aircraft(entry["type_id"])["game_stats"]["hp"]) - int(previous["hp"])
		if damage <= 0:
			continue
		entry["hp"] = int(previous["hp"])
		entry["repair_days"] = repair_days(damage, int(catalog.settings["fleet_settings"]["repair_hp_per_day"]))
		outcome["repair_cost"] += _pay(state, damage * int(catalog.settings["economy_settings"]["repair_cost_per_hp"]))
		outcome["credits"] = state.credits
		outcome["others"].append({"name": str(entry["name"]), "status": "damaged", "repair_days": entry["repair_days"]})


## Krediden öder; yetmiyorsa eldeki kadar alınır (borç yok). Ödenen tutarı döndürür.
static func _pay(state: RefCounted, amount: int) -> int:
	var paid := mini(amount, state.credits)
	state.credits -= paid
	return paid


## Başarılı görevin kredi ödülü: puan × katsayı × zorluk katsayısı (aşağı yuvarlanır).
static func mission_reward(score: int, catalog: RefCounted, difficulty_multiplier := 1.0) -> int:
	return floori(score * float(catalog.settings["economy_settings"]["credits_per_score_point"]) * difficulty_multiplier)


## Hasara göre tamir süresi: her `hp_per_day` hasar için 1 üs günü (yukarı yuvarlanır).
static func repair_days(damage: int, hp_per_day: int) -> int:
	return 0 if damage <= 0 else ceili(float(damage) / float(hp_per_day))


## Bir üs günü: tamir sayaçları ilerler (biten uçak tam canlı olur), uçak ve mühimmat teslimatları yaklaşır.
static func advance_day(state: RefCounted, catalog: RefCounted) -> void:
	var rules: Dictionary = catalog.settings["fleet_settings"]
	state.day += 1
	state.last_emergency = {}
	for entry in state.aircraft:
		if int(entry["repair_days"]) > 0:
			entry["repair_days"] = int(entry["repair_days"]) - 1
			if entry["repair_days"] == 0:
				entry["hp"] = int(catalog.get_aircraft(entry["type_id"])["game_stats"]["hp"])
	var pending: Array = []
	for delivery in state.deliveries:
		var left := int(delivery["days_left"]) - 1
		if left > 0:
			pending.append({"days_left": left, "type_id": delivery["type_id"]})
		else:
			state.add_aircraft(catalog, str(delivery["type_id"]))
	state.deliveries = pending
	var pending_packs: Array = []
	for delivery in state.munition_deliveries:
		var left := int(delivery["days_left"]) - 1
		if left > 0:
			pending_packs.append({"days_left": left, "munition_id": str(delivery["munition_id"]), "count": int(delivery["count"])})
		else:
			add_stock(state, catalog, str(delivery["munition_id"]), int(delivery["count"]))
	state.munition_deliveries = pending_packs
	_order_emergency(state, catalog)
	_order_emergency_pack(state, catalog)
	# Düşman onarımı (KURALLAR §83): her bölgede hasarlı hedef ve savunmalar bir günlük onarılır.
	var repair: Dictionary = catalog.settings.get("enemy_repair", {})
	if not repair.is_empty():
		for world_id in state.worlds:
			WorldState.repair_day(state.worlds[world_id], WorldState.max_hps(catalog, str(world_id)), repair,
				WorldState.ship_ids(catalog, str(world_id)), catalog.settings.get("naval_damage", {}))
			WorldState.redeploy_day(state.worlds[world_id], catalog, str(world_id), repair)


## Depoya mühimmat ekler; `max_stock` üstü kabul edilmez (fazlası düşer). Eklenen adedi döndürür.
static func add_stock(state: RefCounted, catalog: RefCounted, munition_id: String, count: int) -> int:
	var max_stock := int(catalog.get_munition(munition_id)["supply"]["max_stock"])
	var added := clampi(max_stock - state.get_stock(munition_id), 0, count)
	state.munitions[munition_id] = state.get_stock(munition_id) + added
	return added


## Yoldaki paketlerdeki adet.
static func pending_stock(state: RefCounted, munition_id: String) -> int:
	var total := 0
	for delivery in state.munition_deliveries:
		if str(delivery["munition_id"]) == munition_id:
			total += int(delivery["count"])
	return total


## Paket satın alma engeli: "max" (depo + yoldaki + paket üst sınırı aşar), "credits" (kredi yetmiyor) veya "".
static func munition_block_reason(state: RefCounted, catalog: RefCounted, munition_id: String) -> String:
	var supply: Dictionary = catalog.get_munition(munition_id)["supply"]
	if state.get_stock(munition_id) + pending_stock(state, munition_id) + int(supply["pack_size"]) > int(supply["max_stock"]):
		return "max"
	if state.credits < int(supply["pack_price"]):
		return "credits"
	return ""


## Krediyle bir paket sipariş eder: `pack_price` hemen ödenir, `pack_size` adet `delivery_days` üs günü sonra gelir.
## `immediate` (askıda görev varken, KURALLAR §176): paket beklemeden depoya girer ve askıdaki görevin hangarına yazılır.
static func order_munitions(state: RefCounted, catalog: RefCounted, munition_id: String, immediate := false) -> bool:
	if catalog.get_munition(munition_id).is_empty() or munition_block_reason(state, catalog, munition_id) != "":
		return false
	var supply: Dictionary = catalog.get_munition(munition_id)["supply"]
	_pay(state, int(supply["pack_price"]))
	if immediate:
		var added := add_stock(state, catalog, munition_id, int(supply["pack_size"]))
		state.mission_supply["munitions"][munition_id] = int(state.mission_supply["munitions"].get(munition_id, 0)) + added
		return true
	state.munition_deliveries.append({"days_left": int(supply["delivery_days"]), "munition_id": munition_id, "count": int(supply["pack_size"])})
	return true


## Askıdaki göreve teslim listesi boşalır (görev bitti, bırakıldı ya da askıda görev yok).
static func clear_mission_supply(state: RefCounted) -> void:
	state.mission_supply = {"munitions": {}, "aircraft": []}


## Günlük kredi (KURALLAR §72): oyun `today` (YYYY-AA-GG) gününde ilk kez açılıyorsa `daily_credits` eklenir.
## Verilen tutarı döndürür; aynı gün ikinci çağrı 0 verir. Oyunun açılmadığı günler birikmez.
static func grant_daily_credit(state: RefCounted, catalog: RefCounted, today: String) -> int:
	if today == "" or state.last_daily_credit == today:
		return 0
	var amount := int(catalog.settings["economy_settings"]["daily_credits"])
	state.credits += amount
	state.last_daily_credit = today
	return amount


## Satın alma engeli: "locked" (seviyesi gelmedi, KURALLAR §86), "full" (filo sınırı), "credits" (kredi yetmiyor)
## veya "" (sipariş verilebilir).
static func order_block_reason(state: RefCounted, catalog: RefCounted, type_id: String) -> String:
	var rules: Dictionary = catalog.settings["fleet_settings"]
	if not CareerRules.is_unlocked(state, catalog, type_id):
		return "locked"
	if state.aircraft.size() + state.deliveries.size() >= int(rules["max_aircraft"]):
		return "full"
	if state.credits < int(catalog.get_aircraft(type_id)["price"]):
		return "credits"
	return ""


## Krediyle seçilen tipi sipariş eder; `replacement_days` üs günü sonra gelir. Engel varsa false.
static func order_aircraft(state: RefCounted, catalog: RefCounted, type_id: String, immediate := false) -> bool:
	if catalog.get_aircraft(type_id).is_empty() or order_block_reason(state, catalog, type_id) != "":
		return false
	_pay(state, int(catalog.get_aircraft(type_id)["price"]))
	if immediate:   # askıda görev varken uçak beklemeden filoya girer (KURALLAR §176)
		state.mission_supply["aircraft"].append(str(state.add_aircraft(catalog, type_id)["uid"]))
		return true
	state.deliveries.append({"days_left": int(catalog.settings["fleet_settings"]["replacement_days"]), "type_id": type_id})
	return true


## En ucuz uçak tipinin fiyatı; `state` verilirse yalnız seviyesi açılmış tipler sayılır (KURALLAR §86).
static func cheapest_price(catalog: RefCounted, state: RefCounted = null) -> int:
	var types: Array = catalog.get_all_aircraft()
	if state != null:
		types = types.filter(func(a): return CareerRules.is_unlocked(state, catalog, str(a["id"])))
	return int(types.map(func(a): return int(a["price"])).min())


## Acil durum (KURALLAR §87): `fleet_settings.emergency_aircraft_ids` tanımlıysa, hiç uçak ve sipariş kalmayıp kredi
## açık en ucuz uçağa yetmediğinde bu uçaklar hemen ve ücretsiz verilir; taşıyabildikleri en ucuz mühimmatın (adet
## fiyatı) deposu üst sınırına doldurulur. İşlediyse true; ayrıntı `state.last_emergency` içindedir.
static func _grant_emergency(state: RefCounted, catalog: RefCounted) -> bool:
	var ids: Array = catalog.settings["fleet_settings"].get("emergency_aircraft_ids", [])
	if ids.is_empty() or not state.aircraft.is_empty() or not state.deliveries.is_empty() \
			or state.credits >= cheapest_price(catalog, state):
		return false
	var names := []
	var cheapest := ""
	var cheapest_unit := INF
	for type_id in ids:
		state.add_aircraft(catalog, str(type_id))
		names.append(str(catalog.get_aircraft(str(type_id)).get("display_name", type_id)))
		for munition_id in catalog.get_aircraft(str(type_id))["equipment_ids"]:
			var supply: Dictionary = catalog.get_munition(str(munition_id))["supply"]
			var unit := float(supply["pack_price"]) / float(supply["pack_size"])
			if unit < cheapest_unit:
				cheapest_unit = unit
				cheapest = str(munition_id)
	if cheapest != "":
		state.munitions[cheapest] = maxi(state.get_stock(cheapest), int(catalog.get_munition(cheapest)["supply"]["max_stock"]))
	state.last_emergency = {"aircraft": names, "munition_id": cheapest}
	return true


## Aynı tipte, göreve hazır (tamirde olmayan) başka bir uçak: sonuç ekranındaki "Tekrar Dene" kaybedilen ya da
## tamire giren uçağın yerine bunu kullanır (KURALLAR §29). Yoksa boş sözlük.
static func spare_aircraft(state: RefCounted, type_id: String, except_uid: String) -> Dictionary:
	for entry in state.aircraft:
		if entry["type_id"] == type_id and entry["uid"] != except_uid and int(entry["repair_days"]) <= 0:
			return entry
	return {}


## Hangarda depodaki mühimmatlardan en az birini taşıyabilen bir uçak var mı? (Tamirdeki de sayılır.)
static func has_usable_aircraft(state: RefCounted, catalog: RefCounted) -> bool:
	for entry in state.aircraft:
		for munition_id in catalog.get_aircraft(entry["type_id"])["equipment_ids"]:
			if state.get_stock(str(munition_id)) > 0:
				return true
	return false


## Filodaki ya da siparişteki uçakların taşıyabildiği mühimmatlar ile yolda paketi olanlar, katalog sırasıyla.
static func relevant_munition_ids(state: RefCounted, catalog: RefCounted) -> Array:
	var wanted := {}
	for entry in state.aircraft + state.deliveries:
		for munition_id in catalog.get_aircraft(str(entry["type_id"]))["equipment_ids"]:
			wanted[str(munition_id)] = true
	for order in state.munition_deliveries:
		wanted[str(order["munition_id"])] = true
	var result := []
	for munition in catalog.get_all_munitions():
		if wanted.has(str(munition["id"])):
			result.append(str(munition["id"]))
	return result


## Tıkanma önlemi (uçak): hiç uçak ve sipariş yok, kredi en ucuz uçağa da yetmiyorsa 1 ücretsiz başlangıç tipi gönderilir.
## Sipariş verildiyse teslim süresini, verilmediyse 0 döndürür.
static func _order_emergency(state: RefCounted, catalog: RefCounted) -> int:
	if catalog.settings["fleet_settings"].has("emergency_aircraft_ids"):   # yeni kural (§87): teslim beklenmez
		_grant_emergency(state, catalog)
		return 0
	if not state.aircraft.is_empty() or not state.deliveries.is_empty() or state.credits >= cheapest_price(catalog):
		return 0
	var rules: Dictionary = catalog.settings["fleet_settings"]
	var days := int(rules["replacement_days"])
	state.deliveries.append({"days_left": days, "type_id": str(rules["aircraft_id"])})
	return days


## Tıkanma önlemi (mühimmat, KURALLAR §72): uçak var ama hiçbiri depodan silahlanamıyor, yolda paket yok ve kredi
## uçaklardan birinin taşıyabildiği en ucuz pakete yetmiyorsa o paketten 1 tane ücretsiz gönderilir.
## Sipariş verildiyse {munition_id, count, days}, verilmediyse boş sözlük döndürür.
static func _order_emergency_pack(state: RefCounted, catalog: RefCounted) -> Dictionary:
	if state.aircraft.is_empty() or not state.munition_deliveries.is_empty() or has_usable_aircraft(state, catalog):
		return {}
	var cheapest := ""
	for entry in state.aircraft:
		for munition_id in catalog.get_aircraft(entry["type_id"])["equipment_ids"]:
			var price := int(catalog.get_munition(str(munition_id))["supply"]["pack_price"])
			if cheapest == "" or price < int(catalog.get_munition(cheapest)["supply"]["pack_price"]):
				cheapest = str(munition_id)
	if cheapest == "" or state.credits >= int(catalog.get_munition(cheapest)["supply"]["pack_price"]):
		return {}
	var supply: Dictionary = catalog.get_munition(cheapest)["supply"]
	var order := {"days_left": int(supply["delivery_days"]), "munition_id": cheapest, "count": int(supply["pack_size"])}
	state.munition_deliveries.append(order)
	return {"munition_id": cheapest, "count": int(supply["pack_size"]), "days": int(supply["delivery_days"])}
