extends RefCounted
## Filo kuralları (KURALLAR §28, §29): görev sonucunun hangara işlenmesi, tamir, kayıp, satın alma ve tedarik.
## Yalnızca FleetState'i değiştirir; kaydetme çağıranın işidir.

const DifficultyRules := preload("res://scripts/systems/difficulty_rules.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")

const LOSS_REASONS := ["aircraft_lost", "energy_depleted"]   # uçak düştü


## Biten görevi işler. Dönen sözlük: {name, type_id, status: "ok" | "damaged" | "lost", repair_days, delivery_days,
## reward, ammo_cost, repair_cost, credits}. Giderler ödenen tutardır: kredi eksiye düşmez.
## delivery_days yalnızca bu görevden sonra ücretsiz acil uçak sipariş edildiyse 0'dan büyüktür. Uçak hangarda yoksa boş sözlük.
static func apply_mission_result(state: RefCounted, result: Dictionary, catalog: RefCounted) -> Dictionary:
	var uid := str(result.get("aircraft_uid", ""))
	var entry: Dictionary = state.get_aircraft(uid)
	if entry.is_empty():
		return {}
	var rules: Dictionary = catalog.settings["fleet_settings"]
	var outcome := {"name": str(entry["name"]), "type_id": str(entry["type_id"]), "status": "ok", "repair_days": 0, "delivery_days": 0,
		"reward": 0, "ammo_cost": 0, "repair_cost": 0, "credits": 0}
	state.history.append({"day": state.day, "mission_id": str(result["mission_id"]), "success": bool(result["success"]),
		"score": int(result["score"]), "aircraft_uid": uid, "aircraft_name": str(entry["name"])})
	if result["success"]:
		var mission_id := str(result["mission_id"])
		state.best_scores[mission_id] = maxi(int(state.best_scores.get(mission_id, 0)), int(result["score"]))
		outcome["reward"] = mission_reward(int(result["score"]), catalog,
			DifficultyRules.reward_multiplier(catalog, mission_id, str(result.get("difficulty_id", ""))))
		state.credits += outcome["reward"]
	var used: Dictionary = result.get("munitions_used", {})
	outcome["ammo_cost"] = _pay(state, LoadoutRules.credit_cost(used, catalog))
	outcome["credits"] = state.credits
	# Görev bir üs günü sayılır: önce gün ilerler (diğer tamirler), sonra bu görevin hasarı yazılır.
	advance_day(state, catalog)
	_apply_previous(state, result, catalog, outcome)
	if LOSS_REASONS.has(str(result["reason"])):
		state.aircraft.erase(entry)
		outcome["status"] = "lost"
		outcome["delivery_days"] = _order_emergency(state, catalog)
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
	return outcome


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


## Bir üs günü: tamir sayaçları ilerler (biten uçak tam canlı olur), teslimatlar yaklaşır.
static func advance_day(state: RefCounted, catalog: RefCounted) -> void:
	var rules: Dictionary = catalog.settings["fleet_settings"]
	state.day += 1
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
	_order_emergency(state, catalog)


## Satın alma engeli: "full" (filo sınırı), "credits" (kredi yetmiyor) veya "" (sipariş verilebilir).
static func order_block_reason(state: RefCounted, catalog: RefCounted, type_id: String) -> String:
	var rules: Dictionary = catalog.settings["fleet_settings"]
	if state.aircraft.size() + state.deliveries.size() >= int(rules["max_aircraft"]):
		return "full"
	if state.credits < int(catalog.get_aircraft(type_id)["price"]):
		return "credits"
	return ""


## Krediyle seçilen tipi sipariş eder; `replacement_days` üs günü sonra gelir. Engel varsa false.
static func order_aircraft(state: RefCounted, catalog: RefCounted, type_id: String) -> bool:
	if catalog.get_aircraft(type_id).is_empty() or order_block_reason(state, catalog, type_id) != "":
		return false
	_pay(state, int(catalog.get_aircraft(type_id)["price"]))
	state.deliveries.append({"days_left": int(catalog.settings["fleet_settings"]["replacement_days"]), "type_id": type_id})
	return true


## En ucuz uçak tipinin fiyatı.
static func cheapest_price(catalog: RefCounted) -> int:
	return int(catalog.get_all_aircraft().map(func(a): return int(a["price"])).min())


## Aynı tipte, göreve hazır (tamirde olmayan) başka bir uçak: sonuç ekranındaki "Tekrar Dene" kaybedilen ya da
## tamire giren uçağın yerine bunu kullanır (KURALLAR §29). Yoksa boş sözlük.
static func spare_aircraft(state: RefCounted, type_id: String, except_uid: String) -> Dictionary:
	for entry in state.aircraft:
		if entry["type_id"] == type_id and entry["uid"] != except_uid and int(entry["repair_days"]) <= 0:
			return entry
	return {}


## Hangarda eldeki krediyle en az bir mühimmatı yüklenebilen bir uçak var mı? (Tamirdeki de sayılır.)
static func has_usable_aircraft(state: RefCounted, catalog: RefCounted) -> bool:
	for entry in state.aircraft:
		for munition_id in catalog.get_aircraft(entry["type_id"])["equipment_ids"]:
			if int(catalog.get_munition(str(munition_id))["game_stats"]["credit_cost"]) <= state.credits:
				return true
	return false


## Tıkanma önlemi: kullanılabilir uçak ve sipariş yok, kredi en ucuz uçağa da yetmiyorsa 1 ücretsiz başlangıç tipi gönderilir.
## Sipariş verildiyse teslim süresini, verilmediyse 0 döndürür.
static func _order_emergency(state: RefCounted, catalog: RefCounted) -> int:
	if not state.deliveries.is_empty() or has_usable_aircraft(state, catalog) or state.credits >= cheapest_price(catalog):
		return 0
	var rules: Dictionary = catalog.settings["fleet_settings"]
	var days := int(rules["replacement_days"])
	state.deliveries.append({"days_left": days, "type_id": str(rules["aircraft_id"])})
	return days
