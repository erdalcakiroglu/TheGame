extends SceneTree
## Kariyer seviyesi, uçak kilidi, seviye hediyesi ve acil durum (KURALLAR §86–§87). Kayda dokunmaz.
## Çalıştırma: godot --headless --path . --script tests/test_career.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const CareerRules := preload("res://scripts/systems/career_rules.gd")
const DayReport := preload("res://scripts/ui/day_report.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")

const FINAL := "border_final"   # Seviye 1'in son harekâtı, KURALLAR §86
const SAVE := "user://test_career_save.json"

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale(_catalog.language)
	_check("Seviye 1'in son harekâtı ayarda tanımlı", str(_catalog.settings["career_levels"][0]["final_mission_id"]) == FINAL, null)
	_levels()
	_bonus_goals()
	var progress: RefCounted = FleetState.new_game(_catalog)
	progress.best_scores["border_pass_open"] = 500
	var saved: Dictionary = progress.to_dict()
	var errors := PackedStringArray()
	var current: RefCounted = FleetState.from_dict(saved, _catalog, errors)
	_check("geçit sonrası yeni kayıt hâlâ Seviye 1", CareerRules.level(current, _catalog) == 1, errors)
	_check("geçit yalnızca platoyu açar", _catalog.is_mission_open("border_plateau_watch", current.best_scores)
		and not _catalog.is_mission_open(FINAL, current.best_scores), null)
	current.best_scores["border_plateau_watch"] = 500
	_check("plato finali açar", _catalog.is_mission_open(FINAL, current.best_scores), null)
	saved.erase("legacy_level_two")
	var old: RefCounted = FleetState.from_dict(saved, _catalog, errors)
	_check("eski kaydın seviyesi korunur", CareerRules.level(old, _catalog) == 2, errors)
	var restored: RefCounted = FleetState.from_dict(old.to_dict(), _catalog, errors)
	_check("geçici final kıyıyı açar ve sahte puan oluşturmaz", _catalog.is_mission_open("harbor_beacon", restored.best_scores, restored)
		and not restored.best_scores.has(FINAL) and not _catalog.is_mission_open("harbor_shore", restored.best_scores, restored), errors)
	_check("yeni kariyerde finalden önce kıyı kapalı", not _catalog.is_mission_open("harbor_beacon", current.best_scores, current), null)
	var normal: RefCounted = FleetState.new_game(_catalog)
	FleetRules.apply_mission_result(normal, _result(FINAL, true), _catalog)
	_check("normal final kıyıyı açar", _catalog.is_mission_open("harbor_beacon", normal.best_scores, normal), null)
	var beacon := FleetRules.apply_mission_result(normal, _result("harbor_beacon", true), _catalog)
	_check("ilk keşif 750 kredi ve ikinci harekât", beacon["reward"] == 750
		and _catalog.is_mission_open("harbor_shore", normal.best_scores, normal), beacon)
	var shore := FleetRules.apply_mission_result(normal, _result("harbor_shore", true), _catalog)
	_check("kıyı 1000 kredi verir, Seviye 3 açılmaz", shore["reward"] == 1000 and not shore.has("level_up")
		and CareerRules.level(normal, _catalog) == 2, shore)
	var finish: Dictionary = FleetRules.apply_mission_result(restored, _result(FINAL, true), _catalog)
	_check("eski kayıt finalde ikinci hediye almaz", not finish.has("level_up") and int(finish["reward"]) == 1500, finish)
	var survey: Dictionary = FleetRules.apply_mission_result(progress, _result("border_plateau_watch", true), _catalog)
	_check("plato keşfi iki kat ödül verir ve seviyeyi değiştirmez", int(survey["reward"]) == 1000
		and CareerRules.level(progress, _catalog) == 1, survey)
	_check("Kıyı Hattı yalnız Üç Ada görevini açar", _catalog.is_mission_open("harbor_islets", normal.best_scores, normal)
		and not _catalog.is_mission_open("harbor_channel", normal.best_scores, normal), null)
	var islands := _result("harbor_islets", true)
	islands["score"] = 600
	FleetRules.apply_mission_result(normal, islands, _catalog)
	var channel := _result("harbor_channel", true)
	channel["score"] = 600
	var sea := FleetRules.apply_mission_result(normal, channel, _catalog)
	_check("Açık Deniz 1200 kredi verir, Seviye 3 açılmaz", sea["reward"] == 1200 and CareerRules.level(normal, _catalog) == 2, sea)
	_check("Açık Deniz yalnız keşfi açar", _catalog.is_mission_open("harbor_ridge", normal.best_scores, normal)
		and not _catalog.is_mission_open("harbor_airfield", normal.best_scores, normal), null)
	var ridge := _result("harbor_ridge", true)
	ridge["score"] = 600
	var ridge_reward := FleetRules.apply_mission_result(normal, ridge, _catalog)
	_check("keşif 1200 kredi verir ve Kuzey Pisti açılır", ridge_reward["reward"] == 1200
		and _catalog.is_mission_open("harbor_airfield", normal.best_scores, normal), ridge_reward)
	var runway := _result("harbor_airfield", true)
	runway["score"] = 700
	var north := FleetRules.apply_mission_result(normal, runway, _catalog)
	_check("Kuzey Pisti 1750 kredi verir ve seviye 2 sürer", north["reward"] == 1750 and CareerRules.level(normal, _catalog) == 2, north)
	_check("Kuzey Pisti yalnız liman keşfini açar", _catalog.is_mission_open("harbor_docks", normal.best_scores, normal)
		and not _catalog.is_mission_open("harbor_final", normal.best_scores, normal), null)
	var docks := _result("harbor_docks", true)
	docks["score"] = 700
	var port := FleetRules.apply_mission_result(normal, docks, _catalog)
	_check("Liman Işıkları 1400 kredi verir ve finali açar", port["reward"] == 1400
		and _catalog.is_mission_open("harbor_final", normal.best_scores, normal), port)
	var end := _result("harbor_final", true)
	end["score"] = 800
	var interrupted := FleetRules.apply_mission_result(normal, _result("harbor_final", false), _catalog)
	_check("yarım finalde ödül veya seviye yok", interrupted["reward"] == 0 and CareerRules.level(normal, _catalog) == 2, interrupted)
	var final_reward := FleetRules.apply_mission_result(normal, end, _catalog)
	_check("final 2400 kredi ve Seviye 3 verir", final_reward["reward"] == 2400 and CareerRules.level(normal, _catalog) == 3
		and CareerRules.is_unlocked(normal, _catalog, "uav_kizilelma"), final_reward)
	SaveService.save(normal)
	var graduated: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("kayıt yüklenince Seviye 3 ve final puanı korunur", CareerRules.level(graduated, _catalog) == 3
		and graduated.best_scores.get("harbor_final") == 800, graduated.best_scores)
	var replay := FleetRules.apply_mission_result(graduated, end, _catalog)
	_check("Kızılelma bir kez verilir", final_reward.has("level_up") and not replay.has("level_up") and replay["reward"] == 0
		and graduated.aircraft.filter(func(a): return a["type_id"] == "uav_kizilelma").size() == 1, replay)
	_gift()
	_emergency()
	for suffix in ["", ".old", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + suffix)
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _result(mission_id: String, success: bool, uid := "ac_1") -> Dictionary:
	return {"success": success, "reason": "objectives_done" if success else "abandoned", "elapsed": 100.0, "aircraft_hp": 100,
		"aircraft_max_hp": 100, "energy_left": 50, "targets_down": 4, "targets_total": 4, "munitions_used": {}, "munitions_left": {},
		"munitions_lost": {}, "score": 500 if success else 0, "seed": 1, "weather_id": "clear", "mission_id": mission_id,
		"objective": "strike", "aircraft_uid": uid, "difficulty_id": "", "previous_aircraft": []}


func _bonus_goals() -> void:
	for mode in ["easy", "normal", "hard"]:
		var state: RefCounted = FleetState.new_game(_catalog)
		state.best_scores = {"border_final": 500, "harbor_docks": 700}
		var goal: Dictionary = _catalog.get_mission("harbor_final")["bonus_goals"][mode]
		var win := _result("harbor_final", true)
		win.merge({"elapsed": int(goal["minutes"]) * 60, "energy_left": int(goal["energy"]), "difficulty_id": mode}, true)
		for key in ["elapsed", "energy_left"]:
			var attempt: RefCounted = FleetState.new_game(_catalog)
			attempt.best_scores = state.best_scores.duplicate()
			var miss := win.duplicate()
			miss[key] += 0.1 if key == "elapsed" else -1
			var completed := FleetRules.apply_mission_result(attempt, miss, _catalog)
			_check(mode + " koşul kaçınca final geçilir, ek kredi yok " + key, completed.get("bonus") == 0
				and completed["reward"] == 1500 and CareerRules.level(attempt, _catalog) == 3, completed)
		var failed := win.duplicate()
		failed["success"] = false
		var stopped := FleetRules.apply_mission_result(state, failed, _catalog)
		_check(mode + " yarım görev ek krediyi tüketmez", not stopped.has("bonus") and stopped["reward"] == 0, stopped)
		var opening := int(state.credits)
		var earned := FleetRules.apply_mission_result(state, win, _catalog)
		_check(mode + " eşikler dahil ve ek kredi bakiyede", earned.get("bonus") == goal["credits"]
			and state.credits - opening == 1500 + int(goal["credits"]), earned)
		var replay := FleetRules.apply_mission_result(state, win, _catalog)
		_check(mode + " tekrarda ek kredi yok", replay["reward"] == 0 and not replay.has("bonus"), replay)


func _levels() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	_check("yeni oyun Seviye 1'dir", CareerRules.level(state, _catalog) == 1, null)
	_check("başlangıç uçakları açık, diğer altısı kilitli", ["uav_tb2", "uav_anka", "uav_aksungur", "uav_akinci"].all(func(id):
		return CareerRules.is_unlocked(state, _catalog, id)) and ["uav_anka3", "uav_mq9b", "uav_wing_loong2", "uav_kizilelma", "uav_global_hawk",
		"uav_valkyrie"].all(func(id): return not CareerRules.is_unlocked(state, _catalog, id)), null)
	_check("açılma seviyeleri: ANKA-3 2, Kızılelma 3", CareerRules.aircraft_level(_catalog, "uav_anka3") == 2
		and CareerRules.aircraft_level(_catalog, "uav_kizilelma") == 3, null)
	_check("kilitli uçak sipariş edilemez (kredi yetse de)", FleetRules.order_block_reason(state, _catalog, "uav_anka3") == "locked"
		and not FleetRules.order_aircraft(state, _catalog, "uav_anka3") and state.credits == 10000, state.credits)
	_check("açık uçak sipariş edilir", FleetRules.order_block_reason(state, _catalog, "uav_tb2") == ""
		and FleetRules.order_aircraft(state, _catalog, "uav_tb2"), null)
	state.best_scores[FINAL] = 500
	_check("Seviye 1'in son harekâtı tamamlanınca Seviye 2", CareerRules.level(state, _catalog) == 2
		and FleetRules.order_block_reason(state, _catalog, "uav_anka3") == ""
		and FleetRules.order_block_reason(state, _catalog, "uav_kizilelma") == "locked", CareerRules.level(state, _catalog))
	var open := CatalogLoader.new()
	open.load_all()
	open.settings.erase("career_levels")
	_check("seviye ayarı yoksa bütün uçaklar açıktır", CareerRules.is_unlocked(FleetState.new_game(open), open, "uav_kizilelma"), null)


func _gift() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	var failed: Dictionary = FleetRules.apply_mission_result(state, _result(FINAL, false), _catalog)
	_check("bırakılan harekât seviye atlatmaz, ödül vermez", not failed.has("level_up") and state.aircraft.size() == 4
		and int(failed["reward"]) == 0 and CareerRules.level(state, _catalog) == 1, failed)
	var early: Dictionary = FleetRules.apply_mission_result(state, _result("border_watch", true), _catalog)
	_check("ara harekât ödül verir ama seviye atlatmaz", int(early["reward"]) > 0 and not early.has("level_up"), early)
	var done: Dictionary = FleetRules.apply_mission_result(state, _result(FINAL, true), _catalog)
	var types: Array = state.aircraft.map(func(a): return str(a["type_id"]))
	_check("son harekât tamamlanınca Seviye 2 ve hediye ANKA-3", done.get("level_up", {}).get("level", 0) == 2
		and types.count("uav_anka3") == 1 and state.aircraft.size() == 5
		and done["level_up"]["gifts"] == [str(_catalog.get_aircraft("uav_anka3")["display_name"])], [done.get("level_up"), types])
	var credits_before: int = state.credits
	var again: Dictionary = FleetRules.apply_mission_result(state, _result(FINAL, true), _catalog)
	_check("tekrar uçuşunda ödül ve kredi artışı yok", int(again["reward"]) == 0 and state.credits == credits_before, again)
	_check("aynı harekât yeniden tamamlanınca hediye yinelenmez", not again.has("level_up") and state.aircraft.size() == 5, state.aircraft.size())


func _emergency() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.credits = 599   # en ucuz açık uçak (TB2) 600
	state.aircraft.clear()
	for id in state.munitions:
		state.munitions[id] = 0
	FleetRules.advance_day(state, _catalog)
	var types: Array = state.aircraft.map(func(a): return str(a["type_id"]))
	var munition_id := str(state.last_emergency.get("munition_id", ""))
	_check("filo ve kredi tükenince TB2 ve ANKA hemen, ücretsiz verilir", types == ["uav_tb2", "uav_anka"] and state.credits == 599
		and state.deliveries.is_empty(), [types, state.deliveries])
	var cheapest_unit := INF
	var cheapest := ""
	for type_id in ["uav_tb2", "uav_anka"]:
		for id in _catalog.get_aircraft(type_id)["equipment_ids"]:
			var supply: Dictionary = _catalog.get_munition(str(id))["supply"]
			if float(supply["pack_price"]) / float(supply["pack_size"]) < cheapest_unit:
				cheapest_unit = float(supply["pack_price"]) / float(supply["pack_size"])
				cheapest = str(id)
	print("      bilgi: acil durumda doldurulan mühimmat: %s" % munition_id)
	_check("en ucuz mühimmatın deposu üst sınırına dolar, diğerleri boş kalır", munition_id == cheapest
		and state.get_stock(munition_id) == int(_catalog.get_munition(munition_id)["supply"]["max_stock"])
		and state.munitions.keys().all(func(id): return id == munition_id or int(state.munitions[id]) == 0), state.munitions)
	FleetRules.advance_day(state, _catalog)
	_check("uçak varken acil durum yinelenmez", state.aircraft.size() == 2 and state.last_emergency.is_empty(), state.aircraft.size())
	var rich: RefCounted = FleetState.new_game(_catalog)
	rich.aircraft.clear()
	FleetRules.advance_day(rich, _catalog)
	_check("kredi uçak almaya yetiyorsa acil durum işlemez", rich.aircraft.is_empty() and rich.last_emergency.is_empty(), null)
	var waiting: RefCounted = FleetState.new_game(_catalog)
	waiting.aircraft.clear()
	waiting.credits = 0
	waiting.deliveries.append({"days_left": 3, "type_id": "uav_tb2"})
	FleetRules.advance_day(waiting, _catalog)
	_check("yolda uçak varken acil durum işlemez", waiting.aircraft.is_empty(), waiting.aircraft)
	var lost: RefCounted = FleetState.new_game(_catalog)
	lost.credits = 0
	lost.aircraft = [lost.aircraft[0]]
	var crash := _result("border_raid", false)
	crash["reason"] = "aircraft_lost"
	crash["aircraft_hp"] = 0
	var outcome: Dictionary = FleetRules.apply_mission_result(lost, crash, _catalog)
	_check("son uçak düşünce acil durum sonuçta bildirilir", outcome["status"] == "lost" and lost.aircraft.size() == 2
		and (outcome.get("emergency", {}).get("aircraft", []) as Array).size() == 2 and int(outcome["delivery_days"]) == 0, outcome)
	var report: RefCounted = FleetState.new_game(_catalog)
	report.credits = 0
	report.aircraft.clear()
	var text: String = DayReport.advance(report, _catalog)
	_check("gün raporu acil durumu adlarıyla yazar", text.contains(str(_catalog.get_aircraft("uav_tb2")["display_name"]))
		and text.contains(str(_catalog.get_aircraft("uav_anka")["display_name"])), text)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
