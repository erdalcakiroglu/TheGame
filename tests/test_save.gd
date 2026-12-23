extends SceneTree
## Kayıt sistemi testleri (gerçek kayda dokunmaz). Çalıştırma:
##   godot --headless --path . --script tests/test_save.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
## Gerçek ayar dosyasına dokunulmaz.
const TEST_OPTIONS := "user://test_save_options.json"
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const DayReport := preload("res://scripts/ui/day_report.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const DifficultyRules := preload("res://scripts/systems/difficulty_rules.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")

const PATH := "user://test_save.json"

var _failed := 0
var _total := 0


func _init() -> void:
	OptionsService.path = TEST_OPTIONS
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	DirAccess.remove_absolute(TEST_OPTIONS)
	SaveService.path = PATH
	_clean()
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(catalog)
	catalog.settings["briefing_weather_id"] = "clear"   # testler rastgele havaya bağlı kalmasın (KURALLAR §63)
	Texts.load_locale("tr")

	var first := SaveService.load_or_create(catalog)
	var state: RefCounted = first["state"]
	_check("kayıt yoksa yeni oyun oluşur ve yazılır", first["status"] == "new" and FileAccess.file_exists(PATH), first["status"])
	_check("başlangıç kredisi 1500", state.credits == 1500, state.credits)
	_check("başlangıç deposu dolu (§72)", state.munitions == {"light": 16, "standard": 8, "heavy": 4, "teber": 4, "tolun": 4, "cirit": 8, "lumtas": 4, "hellfire": 4, "brimstone": 2, "paveway4": 2, "gbu39": 4, "ba7": 4, "ft9": 4, "ft7": 2, "somj": 0}, state.munitions)
	_check("gün 1, 3 uçak", state.day == 1 and state.aircraft.size() == 3, [state.day, state.aircraft.size()])
	_check("uçaklar tam canlı, ad ve kimlik benzersiz", state.aircraft.map(func(a): return [a["uid"], a["name"], a["hp"], a["repair_days"]]) == [["ac_1", "İHA-01", 100, 0], ["ac_2", "İHA-02", 100, 0], ["ac_3", "İHA-03", 100, 0]], state.aircraft)

	state.day = 7
	state.credits = 1234
	state.get_aircraft("ac_2")["hp"] = 40
	state.get_aircraft("ac_2")["repair_days"] = 3
	state.aircraft.erase(state.get_aircraft("ac_3"))
	state.deliveries.append({"days_left": 5, "type_id": "uav_akinci"})
	state.history.append({"day": 6, "mission_id": "sample_standard", "success": true, "score": 400, "aircraft_uid": "ac_1"})
	state.best_scores["sample_standard"] = 400
	_check("kaydedilir", SaveService.save(state), [])
	var second := SaveService.load_or_create(catalog)
	var loaded: RefCounted = second["state"]
	_check("yüklenir", second["status"] == "loaded", second)
	_check("gün, uçaklar, hasar ve tamir korunur", loaded.day == 7 and loaded.aircraft.size() == 2 and loaded.get_aircraft("ac_2")["hp"] == 40 and loaded.get_aircraft("ac_2")["repair_days"] == 3, loaded.to_dict())
	_check("teslimat, geçmiş ve en iyi puan korunur", loaded.deliveries == [{"days_left": 5, "type_id": "uav_akinci"}] and loaded.history.size() == 1 and loaded.best_scores == {"sample_standard": 400}, loaded.to_dict())
	_check("kredi korunur", loaded.credits == 1234, loaded.credits)
	_check("silinen uçağın kimliği yeniden kullanılmaz", loaded.add_aircraft(catalog, "uav_tb2")["uid"] == "ac_4", [])
	_check("geçici dosya kalmaz", not FileAccess.file_exists(PATH + ".tmp"), [])

	for bad in [["bozuk JSON", "{ day: "], ["eski/yeni sürüm", '{"save_version": 99}'],
			["bilinmeyen uçak tipi", '{"save_version":1,"day":1,"next_number":2,"deliveries":[],"history":[],"best_scores":{},"aircraft":[{"uid":"ac_1","type_id":"yok","name":"x","hp":10,"repair_days":0}]}'],
			["can sınır dışı", '{"save_version":1,"day":1,"next_number":2,"deliveries":[],"history":[],"best_scores":{},"aircraft":[{"uid":"ac_1","type_id":"uav_tb2","name":"x","hp":500,"repair_days":0}]}']]:
		_write(bad[1])
		var result := SaveService.load_or_create(catalog)
		_check("%s: bozuk sayılır, yeni oyun" % bad[0], result["status"] == "corrupt" and result["errors"].size() > 0 and result["state"].aircraft.size() == 3, result)
		_check("%s: eski dosya yedeklenir" % bad[0], FileAccess.get_file_as_string(PATH + ".bak") == bad[1], [])

	# Ana menü durumu gösterir
	SaveService.save(loaded)
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
	root.add_child(menu)
	await process_frame
	_check("menüde üs günü, uçak sayısı ve kredi", menu.summary_values["day"].text == "7" and menu.summary_values["fleet"].text == "3/12"
		and menu.summary_values["credits"].text == UiFormat.group_digits(loaded.credits),
		[menu.summary_values["day"].text, menu.summary_values["fleet"].text, menu.summary_values["credits"].text])
	menu.queue_free()

	# Üs (Komuta Merkezi): hazır, bakımda, tedarikte, doluluk; sonraki gün kaydedilir
	var fleet: RefCounted = FleetState.new_game(catalog)
	fleet.get_aircraft("ac_2")["hp"] = 50
	fleet.get_aircraft("ac_2")["repair_days"] = 2
	fleet.deliveries.append({"days_left": 4})
	fleet.history.append({"day": 1, "mission_id": "training_flight", "success": true, "score": 270, "aircraft_uid": "ac_1", "aircraft_name": "İHA-01"})
	fleet.best_scores["training_flight"] = 270
	SaveService.save(fleet)
	var base: Control = load(SceneFlow.COMMAND_CENTER_PATH).instantiate()
	root.add_child(base)
	await process_frame
	_check("hazır 2, bakımda 1, tedarikte 1, hangar 4/12", base.kpis["ready"].get_value() == "2" and base.kpis["maintenance"].get_value() == "1"
		and base.kpis["supply"].get_value() == "1" and base.kpis["hangar"].get_value() == "4/12",
		[base.kpis["ready"].get_value(), base.kpis["maintenance"].get_value(), base.kpis["supply"].get_value(), base.kpis["hangar"].get_value()])
	var texts := _all_text(base)
	_check("tamir, teslimat ve geçmiş görünür", texts.contains("İHA-02") and texts.contains("Eğitim 1: İlk Uçuş") and texts.contains("270 puan"), texts)
	base._on_next_day()
	await process_frame
	_check("sonraki gün: ekran ve kayıt güncellenir", base.shell.get_status("day") == "2" and SaveService.load_or_create(catalog)["state"].day == 2,
		base.shell.get_status("day"))
	base.queue_free()

	_test_wrong_types(catalog)
	_test_credits(catalog)
	_test_stock_rules(catalog)
	_test_fleet_rules(catalog)
	await _test_mission_updates_fleet(catalog)
	await _test_stock_limits(catalog)
	await _test_order_button(catalog)
	await _test_types(catalog)
	await _test_equipment_and_cards(catalog)
	await _test_difficulty(catalog)
	await _test_new_game(catalog)

	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	DirAccess.remove_absolute(TEST_OPTIONS)
	quit(1 if _failed > 0 else 0)


func _result(uid: String, success: bool, reason: String, hp: int, score := 0) -> Dictionary:
	return {"aircraft_uid": uid, "mission_id": "sample_standard", "success": success, "reason": reason, "aircraft_hp": hp, "score": score}


## Alan türü beklenenden farklıysa betik hatası değil, "bozuk kayıt" sonucu çıkar.
func _test_wrong_types(catalog: RefCounted) -> void:
	var good: Dictionary = load("res://scripts/core/fleet_state.gd").new_game(catalog).to_dict()
	var cases := {
		"sürüm liste": {"save_version": [2]}, "sürüm boş": {"save_version": null},
		"en iyi puan nesne": {"best_scores": {"x": {}}}, "geçmiş günü liste": {"history": [{"day": []}]},
		"geçmiş puanı metin": {"history": [{"score": "çok"}]}, "aşırı büyük kredi": {"credits": 1e30},
	}
	for case_name in cases:
		var data: Dictionary = good.duplicate(true)
		data.merge(cases[case_name], true)
		_clean()
		_write(JSON.stringify(data))
		var result: Dictionary = SaveService.load_or_create(catalog)
		_check("%s: bozuk kayıt bildirilir ve yedeklenir" % case_name, result["status"] == "corrupt"
			and not result["errors"].is_empty() and FileAccess.file_exists(PATH + ".bak"), result["errors"])
	var old: Dictionary = good.duplicate(true)
	old["history"] = [{"day": 1, "mission_id": "sample_standard", "success": true, "score": 10, "aircraft_uid": "ac_1"}]
	_clean()
	_write(JSON.stringify(old))
	_check("eski geçmiş satırı (uçak adı yok) yüklenir", SaveService.load_or_create(catalog)["status"] == "loaded", [])
	_clean()


func _test_fleet_rules(catalog: RefCounted) -> void:
	_check("tamir süresi: 0→0, 1→1, 25→1, 26→2, 80→4", [0, 1, 25, 26, 80].map(func(d): return FleetRules.repair_days(d, 25)) == [0, 1, 1, 2, 4], [])
	var s: RefCounted = FleetState.new_game(catalog)
	var o: Dictionary = FleetRules.apply_mission_result(s, _result("ac_1", true, "objectives_done", 100, 400), catalog)
	_check("hasarsız dönüş: hazır, gün +1", o["status"] == "ok" and s.get_aircraft("ac_1")["repair_days"] == 0 and s.day == 2, o)
	_check("geçmiş ve en iyi puan yazılır", s.history.size() == 1 and s.history[0]["day"] == 1 and s.best_scores["sample_standard"] == 400, s.history)
	o = FleetRules.apply_mission_result(s, _result("ac_2", false, "abandoned", 40), catalog)
	_check("görevi bırakınca uçak hasarıyla döner: 60 hasar = 3 gün", o["status"] == "damaged" and o["repair_days"] == 3 and s.get_aircraft("ac_2")["hp"] == 40 and s.aircraft.size() == 3, o)
	FleetRules.apply_mission_result(s, _result("ac_1", true, "objectives_done", 100, 300), catalog)
	_check("başka görev de tamiri ilerletir", s.get_aircraft("ac_2")["repair_days"] == 2, s.get_aircraft("ac_2"))
	_check("en iyi puan düşmez", s.best_scores["sample_standard"] == 400, s.best_scores)
	FleetRules.advance_day(s, catalog)
	_check("tamir bitmeden can dolmaz", s.get_aircraft("ac_2")["hp"] == 40, [])
	FleetRules.advance_day(s, catalog)
	_check("tamir bitince tam can", s.get_aircraft("ac_2")["repair_days"] == 0 and s.get_aircraft("ac_2")["hp"] == 100, s.get_aircraft("ac_2"))
	s.credits = 1000
	o = FleetRules.apply_mission_result(s, _result("ac_1", false, "aircraft_lost", 0), catalog)
	_check("düşen uçak silinir, otomatik sipariş yok", o["status"] == "lost" and o["delivery_days"] == 0 and s.get_aircraft("ac_1").is_empty() and s.deliveries.is_empty(), [o, s.deliveries])
	_check("600 krediyle sipariş: 5 gün", FleetRules.order_aircraft(s, catalog, "uav_tb2") and s.credits == 400 and s.deliveries == [{"days_left": 5, "type_id": "uav_tb2"}], [s.credits, s.deliveries])
	_check("kredi yetmezse sipariş yok", FleetRules.order_block_reason(s, catalog, "uav_tb2") == "credits" and not FleetRules.order_aircraft(s, catalog, "uav_tb2") and s.credits == 400, s.credits)
	for n in 4:
		FleetRules.advance_day(s, catalog)
	_check("süre dolmadan uçak gelmez", s.aircraft.size() == 2 and s.deliveries == [{"days_left": 1, "type_id": "uav_tb2"}], s.deliveries)
	FleetRules.advance_day(s, catalog)
	_check("5. gün sipariş gelir (yeni kimlik)", s.aircraft.size() == 3 and s.aircraft[2]["uid"] == "ac_4" and s.deliveries.is_empty(), s.aircraft)
	s.credits = 10000
	var ordered := 0
	while FleetRules.order_aircraft(s, catalog, "uav_tb2"):
		ordered += 1
	_check("yoldakilerle en fazla 12 uçak", ordered == 9 and FleetRules.order_block_reason(s, catalog, "uav_tb2") == "full" and s.credits == 4600, [ordered, s.credits])
	var rich: RefCounted = FleetState.new_game(catalog)
	rich.aircraft.resize(1)
	rich.credits = 600
	o = FleetRules.apply_mission_result(rich, _result("ac_1", false, "aircraft_lost", 0), catalog)
	_check("filo boş ama kredi yeterli: ücretsiz uçak yok", rich.aircraft.is_empty() and rich.deliveries.is_empty() and o["delivery_days"] == 0, rich.deliveries)
	var broke: RefCounted = FleetState.new_game(catalog)
	broke.aircraft.resize(1)
	broke.credits = 399
	o = FleetRules.apply_mission_result(broke, _result("ac_1", false, "aircraft_lost", 0), catalog)
	_check("filo boş ve kredi yetmiyor: 1 ücretsiz uçak", o["delivery_days"] == 5 and broke.deliveries == [{"days_left": 5, "type_id": "uav_tb2"}] and broke.credits == 399, [o, broke.deliveries])
	for n in 5:
		FleetRules.advance_day(broke, catalog)
	_check("ücretsiz uçak gelir, yenisi sipariş edilmez", broke.aircraft.size() == 1 and broke.deliveries.is_empty(), broke.aircraft)
	_check("hangarda olmayan uçak: işlem yok", FleetRules.apply_mission_result(s, _result("ac_1", false, "abandoned", 10), catalog).is_empty(), [])


func _test_credits(catalog: RefCounted) -> void:
	_write('{"save_version":1,"day":9,"next_number":2,"deliveries":[],"history":[],"best_scores":{},"aircraft":[{"uid":"ac_1","type_id":"uav_tb2","name":"x","hp":60,"repair_days":2}]}')
	var old := SaveService.load_or_create(catalog)
	_check("eski (v1) kayıt silinmeden yüklenir, 1500 kredi ve başlangıç stoğu alır", old["status"] == "loaded" and old["state"].day == 9
		and old["state"].credits == 1500 and old["state"].aircraft.size() == 1 and old["state"].munitions == FleetState.starting_stock(catalog), old)
	var errors := PackedStringArray()
	var data: Dictionary = FleetState.new_game(catalog).to_dict()
	data.erase("credits")
	_check("v2 kayıtta kredi zorunlu", FleetState.from_dict(data, catalog, errors) == null and not errors.is_empty(), errors)
	var s: RefCounted = FleetState.new_game(catalog)
	var o: Dictionary = FleetRules.apply_mission_result(s, _result("ac_1", true, "objectives_done", 100, 400), catalog)
	_check("başarılı görev: puan kadar kredi", o["reward"] == 400 and o["credits"] == 1900 and s.credits == 1900, o)
	o = FleetRules.apply_mission_result(s, _result("ac_2", false, "abandoned", 100, 200), catalog)
	_check("başarısız görev: kredi yok", o["reward"] == 0 and s.credits == 1900, o)
	_check("mühimmat birim değerleri: hafif 5, standart 20, ağır 40", LoadoutRules.credit_cost({"light": 5, "standard": 1, "heavy": 1}, catalog) == 85, [])
	var r := _result("ac_3", false, "abandoned", 70)
	r["munitions_used"] = {"light": 3, "standard": 2, "heavy": 1}
	r["munitions_left"] = {"light": 1}
	o = FleetRules.apply_mission_result(s, r, catalog)
	_check("mühimmat ödenmez, tamir ödenir: 60", o["ammo_cost"] == 0 and o["repair_cost"] == 60 and s.credits == 1840, o)
	_check("kullanılan depodan düşer, kalan depoda kalır (§72)", s.munitions == {"light": 13, "standard": 6, "heavy": 3, "teber": 4, "tolun": 4, "cirit": 8, "lumtas": 4, "hellfire": 4, "brimstone": 2, "paveway4": 2, "gbu39": 4, "ba7": 4, "ft9": 4, "ft7": 2, "somj": 0}
		and o["munitions_used"] == {"light": 3, "standard": 2, "heavy": 1} and o["munitions_returned"] == {"light": 1}
		and o["munitions_lost"].is_empty() and o["munitions"] == s.munitions, [s.munitions, o])
	s.credits = 30
	r = _result("ac_1", false, "abandoned", 50)
	r["munitions_used"] = {"standard": 1}
	o = FleetRules.apply_mission_result(s, r, catalog)
	_check("kredi eksiye düşmez: eldeki kadar ödenir", o["ammo_cost"] == 0 and o["repair_cost"] == 30 and s.credits == 0, o)
	r = _result("ac_2", false, "aircraft_lost", 0)
	r["munitions_used"] = {"heavy": 1}
	r["munitions_left"] = {"standard": 1, "light": 2}
	r["munitions_lost"] = {"light": 1}
	s.credits = 100
	o = FleetRules.apply_mission_result(s, r, catalog)
	_check("düşen uçak: üstündeki ve önceki kayıpların mühimmatı yitirilir, tamir yok", o["repair_cost"] == 0 and s.credits == 100
		and o["munitions_lost"] == {"light": 3, "standard": 1} and o["munitions_returned"].is_empty()
		and s.munitions["heavy"] == 2 and s.munitions["standard"] == 4 and s.munitions["light"] == 10, [o, s.munitions])


## Depo sınırı (KURALLAR §72): hazırlıkta yükleme, görevde ikmal ve hangar bilgisi.
func _test_stock_limits(catalog: RefCounted) -> void:
	var poor: RefCounted = FleetState.new_game(catalog)
	poor.credits = 50
	poor.munitions["heavy"] = 1
	poor.munitions["standard"] = 0
	poor.aircraft[0]["type_id"] = "uav_akinci"
	poor.aircraft[0]["hp"] = 160
	SaveService.save(poor)
	SceneFlow.go_to_preparation(self, catalog, "sample_basic", "ac_1")
	for i in 3:
		await process_frame
	var prep := current_scene
	prep.fill_with("heavy")
	_check("depoda 1 ağır: yalnızca 1 yüklenir, standart yok", int(prep.loadout["heavy"]) == 1 and not prep.can_add("heavy")
		and not prep.can_add("standard") and prep.add_block_reason("standard") == Texts.t("briefing.no_stock"), prep.loadout)
	prep.fill_with("light")
	_check("kredi 50 olsa da hafif depodan yüklenir", int(prep.loadout["light"]) > 0, prep.loadout)
	_check("hazırlık yükleme değerini ve krediyi yazar", prep.cost_value.text == Texts.t("briefing.cost_value", [str(40 + 5 * int(prep.loadout["light"]))])
		and prep.credits_value.text == "50", [prep.cost_value.text, prep.credits_value.text])
	poor.munitions["standard"] = 2
	poor.munitions["light"] = 2
	SaveService.save(poor)
	SceneFlow.start_mission(self, catalog, {"standard": 2, "light": 1}, "clear", "sample_basic", "ac_1")
	for i in 3:
		await process_frame
	var aircraft: Node2D = current_scene._aircraft
	_check("görev başında depo = stok − yükleme", aircraft.is_depot_limited() and aircraft.get_depot()["standard"] == 0
		and aircraft.get_depot()["light"] == 1, aircraft.get_depot())
	var shortages := [0]
	aircraft.ammo_shortage.connect(func(): shortages[0] += 1)
	aircraft.consume_ammo("standard")
	aircraft.consume_ammo("standard")
	aircraft.consume_ammo("light")
	aircraft._finish_service()
	_check("ikmal depoyu aşmaz: standart yok, hafif depodan 1", aircraft.get_ammo("standard") == 0 and aircraft.get_ammo("light") == 1
		and aircraft.get_depot()["light"] == 0 and shortages[0] == 1, [aircraft.get_ammo("standard"), aircraft.get_ammo("light"), aircraft.get_depot(), shortages])
	var info: Dictionary = current_scene.get_stock_info()
	_check("hangar bilgisi: depo + uçaktaki", info["limited"] and info["stock"]["light"] == 1 and int(info["stock"].get("standard", 0)) == 0, info)
	aircraft.apply_loadout({})
	_check("yükleme azalınca fazlası depoya döner", aircraft.get_ammo("light") == 0 and aircraft.get_depot()["light"] == 1, aircraft.get_depot())
	aircraft.apply_loadout({"light": 1, "standard": 1})
	_check("yeni yükleme depodan alınır, olmayan eksik kalır", aircraft.get_ammo("light") == 1 and aircraft.get_ammo("standard") == 0
		and aircraft.get_depot()["light"] == 0 and shortages[0] == 2, [aircraft.get_ammo_counts(), shortages])
	_check("düşen uçağın mühimmatı depoya dönmez", aircraft.drop_ammo() == {"light": 1} and aircraft.get_ammo_counts().is_empty()
		and aircraft.get_depot()["light"] == 0, aircraft.get_depot())


## Depo kuralları (KURALLAR §72): satın alma, teslimat, üst sınır, günlük kredi, kayıt sürümü 3.
func _test_stock_rules(catalog: RefCounted) -> void:
	var s: RefCounted = FleetState.new_game(catalog)
	_check("MAM-L paketi: 2 adet 40 kredi, 1 gün", FleetRules.munition_block_reason(s, catalog, "standard") == ""
		and FleetRules.order_munitions(s, catalog, "standard") and s.credits == 1460
		and s.munition_deliveries == [{"days_left": 1, "munition_id": "standard", "count": 2}], [s.credits, s.munition_deliveries])
	_check("yoldaki sayılır: depo 8 + yolda 2 + paket 2 ≤ 24", FleetRules.pending_stock(s, "standard") == 2
		and FleetRules.munition_block_reason(s, catalog, "standard") == "", [])
	FleetRules.advance_day(s, catalog)
	_check("paket ertesi gün depoya girer", s.munitions["standard"] == 10 and s.munition_deliveries.is_empty(), [s.munitions, s.munition_deliveries])
	s.munitions["tolun"] = 11
	_check("üst sınır: Tolun 11 + 1 = 12 sığar", FleetRules.order_munitions(s, catalog, "tolun") and s.credits == 1390, s.credits)
	_check("üst sınır: 11 + yolda 1 + 1 > 12 engellenir", FleetRules.munition_block_reason(s, catalog, "tolun") == "max"
		and not FleetRules.order_munitions(s, catalog, "tolun"), [])
	s.credits = 39
	_check("kredi yetmezse paket yok", FleetRules.munition_block_reason(s, catalog, "standard") == "credits"
		and not FleetRules.order_munitions(s, catalog, "standard") and s.credits == 39, s.credits)
	_check("depoya ekleme üst sınırı aşmaz", FleetRules.add_stock(s, catalog, "light", 30) == 24 and s.munitions["light"] == 40, s.munitions["light"])
	_check("bilinmeyen mühimmat sipariş edilmez", not FleetRules.order_munitions(s, catalog, "yok"), [])
	s.credits = 0
	_check("yeni oyun bugünü verilmiş sayar", s.last_daily_credit == Time.get_date_string_from_system(), s.last_daily_credit)
	_check("günlük kredi: o gün ilk açılışta 100", FleetRules.grant_daily_credit(s, catalog, "2030-01-01") == 100 and s.credits == 100
		and s.last_daily_credit == "2030-01-01", [s.credits, s.last_daily_credit])
	_check("aynı gün ikinci kez verilmez", FleetRules.grant_daily_credit(s, catalog, "2030-01-01") == 0 and s.credits == 100, s.credits)
	_check("girilmeyen günler birikmez: yeni gün yine 100", FleetRules.grant_daily_credit(s, catalog, "2030-01-08") == 100 and s.credits == 200, s.credits)
	var errors := PackedStringArray()
	var loaded: RefCounted = FleetState.from_dict(s.to_dict(), catalog, errors)
	_check("v3 kayıt: depo, yoldaki paket ve günlük kredi tarihi korunur", errors.is_empty() and loaded.munitions == s.munitions
		and loaded.munition_deliveries == s.munition_deliveries and loaded.last_daily_credit == "2030-01-08", [errors])
	for bad in [["depoda bilinmeyen mühimmat", func(d): d["munitions"]["yok"] = 3], ["depo sayısı negatif", func(d): d["munitions"]["light"] = -1],
			["yoldaki paket bozuk", func(d): d["munition_deliveries"] = [{"days_left": 1}]],
			["yoldaki paket bilinmeyen", func(d): d["munition_deliveries"] = [{"days_left": 1, "munition_id": "yok", "count": 2}]],
			["tarih sayı", func(d): d["last_daily_credit"] = 5]]:
		var copy: Dictionary = s.to_dict()
		bad[1].call(copy)
		errors = PackedStringArray()
		_check("%s: bozuk sayılır" % bad[0], FleetState.from_dict(copy, catalog, errors) == null and not errors.is_empty(), errors)
	var v2: Dictionary = s.to_dict()
	v2["save_version"] = 2
	for key in ["munitions", "munition_deliveries", "last_daily_credit"]:
		v2.erase(key)
	errors = PackedStringArray()
	loaded = FleetState.from_dict(v2, catalog, errors)
	_check("v2 kayıt: kredi korunur, başlangıç stoğuyla yüklenir", errors.is_empty() and loaded.credits == 200
		and loaded.munitions == FleetState.starting_stock(catalog) and loaded.munition_deliveries.is_empty() and loaded.last_daily_credit == "", [errors])


func _test_order_button(catalog: RefCounted) -> void:
	var state: RefCounted = FleetState.new_game(catalog)
	state.credits = 700
	SaveService.save(state)
	SceneFlow.go_to_logistics(self, catalog, "market")
	for i in 3:
		await process_frame
	var base := current_scene
	_check("sipariş düğmesi açık", not base.order_button.disabled, [])
	base._on_order()
	for i in 2:
		await process_frame
	var saved: RefCounted = SaveService.load_or_create(catalog)["state"]
	_check("sipariş kaydedilir", saved.credits == 100 and saved.deliveries == [{"days_left": 5, "type_id": "uav_tb2"}], saved.to_dict())
	_check("kredi bitince düğme kapanır ve nedeni yazılır", base.order_button.disabled and base.reason_label.visible
		and base.reason_label.text == base.order_button.get_block_reason() and base.reason_label.text != "", base.reason_label.text)


func _test_difficulty(catalog: RefCounted) -> void:
	var base: Dictionary = catalog.get_air_defense("hisar_a")["game_stats"]
	var values := ["easy", "normal", "hard"].map(func(id):
		var s := DifficultyRules.defense_stats(base, catalog.get_difficulty(id))
		return [roundi(s["hit_chance"]), roundi(s["fire_interval"])])
	_check("zorluk: isabet/aralık 50/12, 65/10, 75/8", values == [[50, 12], [65, 10], [75, 8]], values)
	_check("veri değişmez", float(base["hit_chance"]) == 65.0 and float(base["fire_interval"]) == 10.0, base)
	var state: RefCounted = FleetState.new_game(catalog)
	var r := _result("ac_1", true, "objectives_done", 100, 400)
	r["difficulty_id"] = "hard"
	_check("zor: ödül ×1,5", FleetRules.apply_mission_result(state, r, catalog)["reward"] == 600, [])
	r = _result("ac_2", true, "objectives_done", 100, 400)
	r["difficulty_id"] = "easy"
	state = FleetState.new_game(catalog)  # Her zorlukta ilk başarı ödülünü ayrı ölç.
	_check("kolay: ödül ×0,75", FleetRules.apply_mission_result(state, r, catalog)["reward"] == 300, [])
	r = _result("ac_3", true, "objectives_done", 100, 400)
	r["difficulty_id"] = "hard"
	r["mission_id"] = "sample_basic"
	_check("savunmasız görevde zorluk etkisiz", FleetRules.apply_mission_result(state, r, catalog)["reward"] == 400, [])
	SaveService.save(FleetState.new_game(catalog))
	SceneFlow.go_to_preparation(self, catalog, "sample_complex", "ac_1", "hard")
	for i in 3:
		await process_frame
	_check("hazırlık zorluk etkisini yazar", current_scene.difficulty_info.text == "Savunma isabeti +10 puan · atış aralığı ×0.8 · ödül ×1.5",
		current_scene.difficulty_info.text)
	current_scene.change_count("light", 1)
	current_scene._on_start()
	for i in 3:
		await process_frame
	var defense: Node2D = current_scene._air_defenses[0]
	_check("görevdeki savunma zorluğa göre kurulur", defense.hit_chance == 75.0 and is_equal_approx(defense.fire_interval, 8.0), [defense.hit_chance, defense.fire_interval])
	current_scene._controller.abandon()
	for i in 3:
		await process_frame
	_check("sonuç ekranı zorluğu yazar", _all_text(current_scene).contains("Örnek C · Zorluk: Zor"), _all_text(current_scene))


func _test_new_game(catalog: RefCounted) -> void:
	var state: RefCounted = FleetState.new_game(catalog)
	state.credits = 9999
	state.day = 12
	SaveService.save(state)
	SceneFlow.go_to_menu(self)
	for i in 3:
		await process_frame
	var menu := current_scene
	menu.menu_buttons["new_career"].pressed.emit()
	await process_frame
	_check("yeni oyun onay ister, kayıt değişmez", menu.new_career_dialog.visible and SaveService.load_or_create(catalog)["state"].credits == 9999, [])
	menu.new_career_dialog.get_ok_button().pressed.emit()
	await process_frame
	var fresh: RefCounted = SaveService.load_or_create(catalog)["state"]
	# Ana menü kendi kataloğunu yükler: gerçek başlangıç (KURALLAR §77) — 10.000 kredi, her tipten bir uçak, dolu depo.
	var real := CatalogLoader.new()
	real.load_all()
	var types: Array = real.get_all_aircraft().map(func(a): return str(a["id"]))
	_check("onayla sıfırlanır: 10.000 kredi, dört başlangıç uçağı (KURALLAR §85)", fresh.day == 1 and fresh.credits == 10000
		and fresh.aircraft.map(func(a): return str(a["type_id"])) == ["uav_tb2", "uav_anka", "uav_aksungur", "uav_akinci"]
		and types.size() == 10, fresh.to_dict())
	_check("yeni oyunda depo dolu (her mühimmat üst sınırında)", real.get_all_munitions().all(func(m):
		return fresh.get_stock(str(m["id"])) == int(m["supply"]["max_stock"]) and int(m["supply"]["max_stock"]) > 0), fresh.munitions)
	_check("eski kayıt .old olarak saklanır", FileAccess.get_file_as_string(PATH + ".old").contains("9999"), [])
	DirAccess.remove_absolute(PATH + ".old")


## Uçak tipleri: fiyat, teslimat, eski kayıt, üs seçimi ve görevde tipin değerleri.
func _test_types(catalog: RefCounted) -> void:
	var types: Array = catalog.get_all_aircraft().map(func(a): return [a["id"], int(a["price"]), int(a["game_stats"]["hp"]), int(a["game_stats"]["equipment_slots"])])
	_check("on tip: fiyat, can, yuva", types == [["uav_tb2", 600, 100, 24], ["uav_anka", 700, 80, 16], ["uav_akinci", 1100, 160, 36], ["uav_anka3", 1500, 90, 20], ["uav_kizilelma", 1800, 110, 24],
		["uav_aksungur", 900, 130, 14], ["uav_mq9b", 1300, 150, 18],
		["uav_wing_loong2", 800, 110, 12], ["uav_global_hawk", 1600, 120, 0], ["uav_valkyrie", 1000, 70, 6]], types)
	var s: RefCounted = FleetState.new_game(catalog)
	s.credits = 1000
	_check("Akıncı için kredi yetmez, ANKA için yeter", FleetRules.order_block_reason(s, catalog, "uav_akinci") == "credits" and FleetRules.order_aircraft(s, catalog, "uav_anka") and s.credits == 300, s.credits)
	for n in 5:
		FleetRules.advance_day(s, catalog)
	_check("sipariş edilen tip kendi canıyla gelir", s.aircraft[3]["type_id"] == "uav_anka" and s.aircraft[3]["hp"] == 80, s.aircraft[3])
	_check("bilinmeyen tip sipariş edilemez", not FleetRules.order_aircraft(s, catalog, "yok"), [])
	var errors := PackedStringArray()
	var data: Dictionary = s.to_dict()
	data["deliveries"] = [{"days_left": 2}]
	var old: RefCounted = FleetState.from_dict(data, catalog, errors)
	_check("tipsiz eski teslimat başlangıç tipi olur", old != null and old.deliveries == [{"days_left": 2, "type_id": "uav_tb2"}], errors)
	data["deliveries"] = [{"days_left": 2, "type_id": "yok"}]
	_check("bilinmeyen teslimat tipi reddedilir", FleetState.from_dict(data, catalog, errors) == null, errors)
	s.credits = 2000
	SaveService.save(s)
	SceneFlow.go_to_logistics(self, catalog, "market")
	for i in 3:
		await process_frame
	var base := current_scene
	base.select("uav_akinci")
	var stats := _all_text(base.stats_grid).split("\n")
	var heavy: Dictionary = catalog.get_aircraft("uav_akinci")
	_check("tedarik: seçilen tipin değerleri ve fiyatı", stats.has("160")
		and stats.has(Texts.t("hangar_v2.speed_value", [UiFormat.group_digits(roundi(float(heavy["game_stats"]["move_speed"]) * float(heavy["instrument_display"]["speed_scale"])))]))
		and stats.has(Texts.t("hangar_v2.slots_value", [heavy["game_stats"]["equipment_slots"]])) and stats.has(Texts.t("distance.km", ["24,6"]))
		and _all_text(base).contains("1.100 kredi"), stats)
	base._on_order()
	await process_frame
	var saved: RefCounted = SaveService.load_or_create(catalog)["state"]
	_check("tedarik: ağır İHA siparişi kaydedilir", saved.credits == 900 and saved.deliveries[-1]["type_id"] == "uav_akinci", saved.to_dict())
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "sample_basic", "ac_4")
	for i in 3:
		await process_frame
	var aircraft: Node2D = current_scene._aircraft
	_check("görevde ANKA'nın değerleri", aircraft.max_hp == 80 and float(aircraft.max_energy) == 100.0 and float(aircraft.sensors["camera_range"]) == 900.0, [aircraft.max_hp, aircraft.max_energy])


## Araca göre mühimmat, ANKA-3 kilit çarpanı, tıkanma önlemi ve bilgi kartı.
func _test_equipment_and_cards(catalog: RefCounted) -> void:
	var equip: Array = catalog.get_all_aircraft().map(func(a): return a["equipment_ids"])
	var all := ["light", "standard", "heavy", "teber", "tolun", "somj"]
	_check("araç başına mühimmat (§73)", equip == [["light", "standard", "cirit"], ["light", "standard", "cirit"],
		["light", "standard", "heavy", "cirit", "lumtas", "teber", "tolun", "somj"], ["teber", "tolun", "somj"], all,
		["light", "standard", "cirit", "lumtas", "teber"], ["hellfire", "brimstone", "gbu39", "paveway4"], ["ba7", "ft9", "ft7"], [], ["gbu39"]], equip)
	for a in catalog.get_all_aircraft():
		var slots := int(a["game_stats"]["equipment_slots"])
		for munition_id in a["equipment_ids"]:
			_check("%s en az bir %s taşır" % [a["id"], munition_id],
				int(catalog.get_munition(munition_id)["game_stats"]["capacity_cost"]) <= slots, slots)
	var fresh: RefCounted = FleetState.new_game(catalog)
	var start_type := str(catalog.settings["fleet_settings"]["aircraft_id"])
	_check("ilgili mühimmat: yalnız filonun taşıdıkları, katalog sırasıyla",
		FleetRules.relevant_munition_ids(fresh, catalog) == ["light", "standard", "cirit"] or start_type != "uav_tb2",
		FleetRules.relevant_munition_ids(fresh, catalog))
	fresh.deliveries.append({"days_left": 2, "type_id": "uav_valkyrie"})
	fresh.munition_deliveries.append({"days_left": 1, "munition_id": "ft7", "count": 1})
	_check("ilgili mühimmat: siparişteki uçak ve yoldaki paket de sayılır",
		FleetRules.relevant_munition_ids(fresh, catalog).has("gbu39") and FleetRules.relevant_munition_ids(fresh, catalog).has("ft7")
		and not FleetRules.relevant_munition_ids(fresh, catalog).has("hellfire"), FleetRules.relevant_munition_ids(fresh, catalog))
	var s: RefCounted = FleetState.new_game(catalog)
	s.aircraft = []
	s.add_aircraft(catalog, "uav_anka3")
	s.munitions["teber"] = 0
	s.munitions["tolun"] = 0
	s.credits = 69
	_check("ANKA-3, depoda Teber/Tolun yok: kullanılabilir uçak yok", not FleetRules.has_usable_aircraft(s, catalog), [])
	var report := DayReport.advance(s, catalog)
	_check("tıkanınca ücretsiz uçak değil, en ucuz uygun paket (Tolun, 70) gönderilir (§72, §74)", s.deliveries.is_empty()
		and s.munition_deliveries == [{"days_left": 3, "munition_id": "tolun", "count": 1}], [s.deliveries, s.munition_deliveries])
	_check("gün raporu ücretsiz paketi yazar", report.contains(Texts.t("base.day_emergency_pack")), report)
	FleetRules.advance_day(s, catalog)
	_check("yolda paket varken ikincisi gönderilmez", s.munition_deliveries.size() == 1, s.munition_deliveries)
	FleetRules.advance_day(s, catalog)
	FleetRules.advance_day(s, catalog)
	_check("paket 3 gün sonra gelir: Tolun 1", s.munitions["tolun"] == 1 and s.munition_deliveries.is_empty()
		and FleetRules.has_usable_aircraft(s, catalog), s.munitions)
	s.munitions["tolun"] = 0
	s.credits = 70
	FleetRules.advance_day(s, catalog)
	_check("70 kredi Tolun paketine yeter: ücretsiz paket yok", s.munition_deliveries.is_empty(), s.munition_deliveries)
	# Tamirde olmayan uçak, tipin canı değişse de tam canlı yüklenir
	var errors := PackedStringArray()
	var data: Dictionary = FleetState.new_game(catalog).to_dict()
	data["aircraft"][0]["type_id"] = "uav_anka"
	data["aircraft"][0]["hp"] = 60
	_check("eski kayıttaki sağlam uçak yeni tam cana çekilir", FleetState.from_dict(data, catalog, errors).get_aircraft("ac_1")["hp"] == 80, errors)
	# Eski uçak kimlikleri güncel kimliğe çevrilir (KURALLAR §174).
	var legacy: Dictionary = FleetState.new_game(catalog).to_dict()
	legacy["aircraft"][0]["type_id"] = "uav_01"
	legacy["aircraft"][1]["type_id"] = "uav_scout"
	legacy["aircraft"][1]["hp"] = 60
	legacy["deliveries"] = [{"days_left": 2, "type_id": "uav_honaz"}, {"days_left": 3, "type_id": "uav_agri"}]
	errors.clear()
	var migrated: RefCounted = FleetState.from_dict(legacy, catalog, errors)
	_check("eski uçak kimlikleri yüklenirken güncel kimliğe çevrilir", migrated != null and migrated.aircraft[0]["type_id"] == "uav_tb2"
		and migrated.aircraft[1]["type_id"] == "uav_anka" and migrated.deliveries.map(func(d): return d["type_id"]) == ["uav_valkyrie", "uav_mq9b"], errors)
	var renames: Dictionary = catalog.settings["fleet_settings"]["legacy_aircraft_ids"]
	_check("yedi eski kimliğin hepsi var olan bir uçağa gider", renames.size() == 7 and renames.keys().all(func(id): return catalog.get_aircraft(id).is_empty() and not catalog.get_aircraft(renames[id]).is_empty()), renames)

	var fleet: RefCounted = FleetState.new_game(catalog)
	fleet.aircraft = []
	fleet.add_aircraft(catalog, "uav_anka3")
	fleet.credits = 1000
	SaveService.save(fleet)
	SceneFlow.go_to_preparation(self, catalog, "sample_standard", "ac_4")
	for i in 3:
		await process_frame
	var prep := current_scene
	_check("hazırlıkta yalnızca aracın mühimmatı", prep.munition_rows.keys() == ["teber", "tolun", "somj"], prep.munition_rows.keys())
	prep.change_count("light", 1)
	_check("taşınamayan mühimmat eklenemez", prep.loadout.is_empty(), prep.loadout)
	prep.aircraft_info_button.pressed.emit()
	var text: String = prep._info_card.get_body_text()
	_check("araç bilgi kartı: teknik bilgi, oyun değeri, kilit, not", prep._info_card.visible and prep._info_card.title == "TUSAŞ ANKA-3"
		and text.contains("Menşei: Türkiye") and text.contains("Azami kalkış ağırlığı: 7.250 kg") and text.contains("Gövde 90 · seyir hızı %d km/sa" % roundi(63.0 * float(catalog.get_aircraft("uav_anka3")["instrument_display"]["speed_scale"]))) and text.contains("bu uçağa menzili %35") and text.contains("doğrulanmamıştır"), text)
	prep._info_card.hide()
	prep.munition_rows["tolun"]["info"].pressed.emit()
	text = prep._info_card.get_body_text()
	_check("mühimmat bilgi kartı", prep._info_card.title == "TOLUN" and text.contains("Menzil: 102 km") and text.contains("menzil 101 km"), text)
	prep._info_card.hide()
	SceneFlow.start_mission(self, catalog, {"teber": 1}, "clear", "sample_standard", "ac_4")
	for i in 3:
		await process_frame
	var defense: Node2D = current_scene._air_defenses[0]
	var radar: Node2D = current_scene._air_defenses[1]
	var ranges := [current_scene.sight.effective_range(defense, defense.weapon_range, 1000.0),
		current_scene.sight.effective_range(radar, radar.weapon_range, 1000.0),
		current_scene.sight.effective_range(radar, radar.weapon_range, 11000.0)]
	# 1.000 m'de eğik menzil payı küçüktür: SUNGUR 358,5, HİSAR A+ 499,4 x 0,35 (KURALLAR §55, §131)
	_check("ANKA-3: kızılötesi tam, radarlı %35 menzil, tavan üstü 0", absf(ranges[0] - 358.5) < 0.5
		and absf(ranges[1] - 174.8) < 0.5 and ranges[2] == 0.0, ranges)
	var high: float = current_scene.sight.horizontal_reach(500.0, 9100.0)
	_check("eğik menzil: 15 km'lik savunmanın 9.100 m'deki uçağa yerdeki erişimi √(15² − 9,1²) = 11,9 km → 446",
		absf(high - 445.8) < 0.5 and current_scene.sight.horizontal_reach(500.0, 0.0) == 500.0
		and current_scene.sight.horizontal_reach(500.0, 15000.0) == 0.0, high)


## Uçtan uca: hangardaki uçakla görev → hasar → kayıt → sonuç ekranı.
func _test_mission_updates_fleet(catalog: RefCounted) -> void:
	SaveService.save(FleetState.new_game(catalog))
	SceneFlow.start_mission(self, catalog, {"light": 1}, "clear", "sample_basic", "ac_3")
	for i in 3:
		await process_frame
	current_scene._aircraft.apply_damage(30)
	current_scene._controller.abandon()
	for i in 3:
		await process_frame
	var saved: RefCounted = SaveService.load_or_create(catalog)["state"]
	_check("görev sonrası kayıt: 30 hasar = 2 gün", saved.get_aircraft("ac_3")["repair_days"] == 2 and saved.get_aircraft("ac_3")["hp"] == 70 and saved.day == 2, saved.to_dict())
	var text := _all_text(current_scene)
	_check("sonuç ekranı tamiri yazar", text.contains("İHA-03") and text.contains(Texts.t("debrief.status_damaged", [2])), text)
	_check("sonuç ekranı krediyi yazar", text.contains(Texts.t("debrief.credits_row", ["0", "−60"]))
		and text.contains(Texts.t("debrief.balance", [UiFormat.group_digits(1440)])), text)
	_check("kullanılmayan mühimmat depoya döner", saved.munitions["light"] == 16, saved.munitions)
	_check("tamirdeki uçakla tekrar denenmez: hazır yedek uçar (§29)", not current_scene.retry_button.disabled
		and current_scene.retry_uid == "ac_1", current_scene.retry_uid)
	# Düşen uçak
	SceneFlow.start_mission(self, catalog, {"light": 1}, "clear", "sample_basic", "ac_1")
	for i in 3:
		await process_frame
	current_scene._aircraft.apply_damage(1000)
	current_scene._controller.check()
	current_scene.offer_replacement()
	current_scene._hud.hangar_panel.abandon_pressed.emit()   # yedek almadan görevi bırakma
	for i in 3:
		await process_frame
	saved = SaveService.load_or_create(catalog)["state"]
	_check("düşen uçak kayıttan silinir", saved.get_aircraft("ac_1").is_empty() and saved.aircraft.size() == 2, saved.aircraft)
	_check("düşen uçağın üstündeki mühimmat yitirilir", saved.munitions["light"] == 15, saved.munitions)
	# Enkaz patlaması için sonuç ekranı kısa süre bekler.
	await create_timer(float(catalog.settings["ui_settings"]["wreck_delay_seconds"]) + 0.5).timeout
	for i in 3:
		await process_frame
	_check("sonuç ekranı kaybı yazar", _all_text(current_scene).contains("İHA-01") and _all_text(current_scene).contains(Texts.t("debrief.status_lost")),
		_all_text(current_scene))


func _button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for child in node.get_children():
		var found := _button(child, text)
		if found != null:
			return found
	return null


func _all_text(node: Node) -> String:
	var text := ""
	if node is Label:
		text += (node as Label).text + "\n"
	for child in node.get_children():
		text += _all_text(child)
	return text


func _write(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clean() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
