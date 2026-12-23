extends SceneTree
## Ekipman yükleme, atış kuralları ve metin dosyası testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_gameplay.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const FixedBalance := preload("res://tests/fixed_balance.gd")
const Texts := preload("res://scripts/core/texts.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const EventLog := preload("res://scripts/systems/event_log.gd")
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")

var _failed := 0
var _total := 0
var _catalog: RefCounted


func _init() -> void:
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	_test_loadout_rules()
	_test_munition_catalog_values()
	FixedBalance.apply(_catalog)   # sonraki kural testleri denge değerlerinden bağımsız
	FixedBalance.pin_ranges(_catalog)
	_test_attack_rules()
	_test_each_munition_class()
	_test_texts()
	_test_seeded_randomness()
	_test_hit_boundaries()
	_test_event_log()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _test_loadout_rules() -> void:
	var slots := 3
	var empty := {}
	_check("boş yükleme maliyeti 0", LoadoutRules.total_cost(empty, _catalog) == 0, [])
	_check("hafif eklenebilir", LoadoutRules.can_add(empty, "light", _catalog, slots), [])
	_check("ağır tek başına sığar", LoadoutRules.can_add(empty, "heavy", _catalog, slots), [])
	var l1 := {"standard": 1}
	_check("standart(2)+hafif(1)=3 sığar", LoadoutRules.can_add(l1, "light", _catalog, slots), [])
	_check("standart(2)+standart(2)=4 sığmaz", not LoadoutRules.can_add(l1, "standard", _catalog, slots), [])
	_check("standart(2)+ağır(3) sığmaz", not LoadoutRules.can_add(l1, "heavy", _catalog, slots), [])
	var l3 := {"light": 3}
	_check("3 hafif maliyeti 3", LoadoutRules.total_cost(l3, _catalog) == 3, [])
	_check("3 hafif sonrası dolu", not LoadoutRules.can_add(l3, "light", _catalog, slots), [])
	_check("yükleme adedi sayılır", LoadoutRules.count({"light": 2, "standard": 1}) == 3, [])


## KURALLAR §3 tablosuyla katalog değerleri aynı mı.
func _test_munition_catalog_values() -> void:
	var expected := {"light": [30, 85, 1, 360], "standard": [60, 80, 2, 500], "heavy": [100, 70, 3, 700]}
	for id in expected:
		var s: Dictionary = _catalog.get_munition(id)["game_stats"]
		var got := [int(s["damage"]), int(s["base_hit_chance"]), int(s["capacity_cost"]), int(s["range"])]
		_check("KURALLAR §3 değerleri: %s" % id, got == expected[id], got)


func _make_aircraft(loadout: Dictionary, at: Vector2) -> Node2D:
	var a: Node2D = AircraftScene.instantiate()
	a.setup(_catalog.get_aircraft("uav_tb2"), at, Vector2(2048, 2048))
	a.set_loadout(loadout)
	return a


func _make_target(target_id: String, at: Vector2) -> Node2D:
	var t: Node2D = GroundObjectScene.instantiate()
	t.setup("t_" + target_id, _catalog.get_ground_target(target_id), at)
	return t


func _test_attack_rules() -> void:
	var combat := _always_hit_combat()
	var target := _make_target("command_center", Vector2(1000, 1000))
	var aircraft := _make_aircraft({"light": 1, "standard": 1}, Vector2(1000, 1100))
	_check("ilk mühimmat varsayılan seçili gelir", aircraft.selected_munition_id == "light", aircraft.selected_munition_id)
	aircraft.selected_munition_id = ""
	var r: Dictionary = combat.request_attack(aircraft, target)
	_check("mühimmat seçilmeden atış reddedilir", not r["ok"] and r["reason"] == "no_munition_selected", r)
	_check("seçilmeyen yükleme: mühimmat yoksa seçilemez", not aircraft.select_munition("heavy"), [])
	aircraft.select_munition("light")
	aircraft.position = Vector2(1000, 1000 + 181)
	r = combat.request_attack(aircraft, target)
	_check("hafif menzil dışı (181) reddedilir", not r["ok"] and r["reason"] == "out_of_range", r)
	_check("reddedilen atış mühimmat harcamaz", aircraft.get_ammo("light") == 1 and target.hp == 150, [])
	aircraft.position = Vector2(1000, 1000 + 180)
	r = combat.request_attack(aircraft, target)
	_check("hafif tam menzilde (180) atış olur", r["ok"], r)
	_check("hafif hasar 20 uygulanır", target.hp == 130, target.hp)
	_check("mühimmat 1 azalır", aircraft.get_ammo("light") == 0, aircraft.get_ammo("light"))
	_check("biten mühimmattan eldeki ilk mühimmata geçilir", aircraft.selected_munition_id == "standard", aircraft.selected_munition_id)
	_check("biten mühimmat seçilemez", not aircraft.select_munition("light") and aircraft.selected_munition_id == "standard", [])
	var single := _make_aircraft({"light": 1}, Vector2(1000, 1100))
	single.consume_ammo("light")
	_check("mühimmat kalmayınca seçim kalkar", single.selected_munition_id == "", single.selected_munition_id)
	single.free()
	# Menzil mühimmata göre değişir
	var far := _make_target("command_center", Vector2(1000, 1000))
	var gunner := _make_aircraft({"light": 1, "standard": 1, "heavy": 1}, Vector2(1000, 1300))
	for case in [["light", false, 180], ["standard", false, 250], ["heavy", true, 320]]:
		gunner.select_munition(case[0])
		r = combat.request_attack(gunner, far)
		_check("300 birimden %s: %s" % [case[0], "atış olur" if case[1] else "menzil dışı"], r["ok"] == case[1] and r["range"] == case[2], r)
	# Menzil halkaları yalnızca seçiliyken ve eldeki mühimmatlar için
	gunner.set_munition_ranges({"light": 180.0, "standard": 250.0, "heavy": 320.0})
	_check("seçili değilken halka yok", gunner.get_range_rings().is_empty(), [])
	gunner.select()
	gunner.select_munition("standard")
	var rings: Array = gunner.get_range_rings()
	_check("biten mühimmatın halkası yok", rings.size() == 2, rings)
	_check("seçili mühimmatın halkası vurgulu", rings.filter(func(x): return x["active"]).map(func(x): return x["radius"]) == [250.0], rings)
	gunner.free()
	far.free()
	# Devre dışı hedefe atış
	var weak := _make_target("radar", Vector2(500, 500))
	weak.apply_damage(1000)
	aircraft.position = Vector2(500, 600)
	aircraft.select_munition("standard")
	r = combat.request_attack(aircraft, weak)
	_check("devre dışı hedefe atış reddedilir", not r["ok"] and r["reason"] == "target_disabled", r)
	_check("devre dışı hedefe atış mühimmat harcamaz", aircraft.get_ammo("standard") == 1, [])
	aircraft.free()
	target.free()
	weak.free()


## Her sınıfın hasarı ve maliyeti kataloğa göre uygulanır (KURALLAR §8).
func _test_each_munition_class() -> void:
	var combat := _always_hit_combat()
	for munition in _catalog.get_all_munitions():
		var id: String = munition["id"]
		var damage := int(munition["game_stats"]["damage"])
		var target := _make_target("command_center", Vector2(1000, 1000))
		# asgari menzilin dışında (Teber 180) ama azami menzilin içinde
		var gap := maxf(100.0, float(munition["game_stats"]["min_range"]) + 20.0)
		var aircraft := _make_aircraft({id: 1}, Vector2(1000, 1000 + gap))
		aircraft.select_munition(id)
		var r: Dictionary = combat.request_attack(aircraft, target)
		_check("%s: atış başarılı" % id, r["ok"], r)
		_check("%s: hasar kataloğa göre (%d)" % [id, damage], target.hp == maxi(0, 150 - damage) and r["damage"] == damage, target.hp)
		_check("%s: bir mühimmat harcanır" % id, aircraft.get_ammo(id) == 0, [])
		aircraft.free()
		target.free()
	# Hedefin devre dışı kalması sonuçta bildirilir
	var radar := _make_target("radar", Vector2(500, 500))  # 60 can
	var plane := _make_aircraft({"heavy": 1}, Vector2(500, 600))
	plane.select_munition("heavy")
	var res: Dictionary = combat.request_attack(plane, radar)
	_check("ağır (70) radarı (60) devre dışı bırakır", res["ok"] and res["target_disabled"] and radar.is_disabled, res)
	plane.free()
	radar.free()


func _test_texts() -> void:
	_check("tr dil dosyası yüklenir", Texts.load_locale("tr") == "", [])
	_check("var olan anahtar çevrilir", Texts.t("briefing.start") == "Görevi Başlat", Texts.t("briefing.start"))
	_check("argüman yerleşir", Texts.t("prep.capacity", [2, 3]) == "Kapasite: 2 / 3", Texts.t("prep.capacity", [2, 3]))
	_check("eksik anahtar görünür kalır", Texts.t("yok.anahtar") == "[yok.anahtar]", [])
	_check("olmayan dil hata verir", Texts.load_locale("xx") != "", [])
	Texts.load_locale("tr")
	for key in ["attack.hit", "attack.out_of_range", "attack.no_ammo", "attack.no_munition_selected", "attack.target_disabled", "attack.target_destroyed", "move.rejected", "state.ready", "state.moving", "state.servicing", "attack.servicing", "move.blocked_servicing", "aircraft.service_started"]:
		_check("metin anahtarı var: %s" % key, Texts.has_key(key), [])


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)


# --- 0.0.7: seed, rastgele sonuçlar, olay kaydı ---

class StubRandom extends RefCounted:
	var next_roll := 0.0
	var calls := 0
	func roll_percent() -> float:
		calls += 1
		return next_roll


func _always_hit_combat() -> RefCounted:
	var combat := CombatSystem.new(_catalog, RandomService.new(1))
	combat.hit_modifier = 100.0
	return combat


## Aynı komut dizisini verilen seed ile çalıştırır; her atışın [isabet, zar] değerlerini döndürür.
func _run_sequence(seed_value: int, munition_id: String, attacks: int, modifier := 0.0) -> Array:
	var combat := CombatSystem.new(_catalog, RandomService.new(seed_value))
	combat.hit_modifier = modifier
	var target := _make_target("command_center", Vector2(1000, 1000))
	var aircraft := _make_aircraft({munition_id: attacks}, Vector2(1000, 1100))
	var outcomes: Array = []
	for i in attacks:
		target.repair(1000)  # hedef devre dışı kalıp atışı reddetmesin
		aircraft.select_munition(munition_id)
		var r: Dictionary = combat.request_attack(aircraft, target)
		outcomes.append([r["hit"], r["roll"]])
	aircraft.free()
	target.free()
	return outcomes


func _test_seeded_randomness() -> void:
	var a := _run_sequence(42, "light", 40)
	var b := _run_sequence(42, "light", 40)
	_check("aynı seed + aynı komutlar = aynı sonuçlar", a == b, [])
	var c := _run_sequence(43, "light", 40)
	_check("farklı seed farklı sonuç verir", a != c, [])
	var in_range := true
	for outcome in a:
		if outcome[1] < 0.0 or outcome[1] >= 100.0:
			in_range = false
	_check("zar değerleri [0,100) aralığında", in_range, [])
	var hits := 0
	for outcome in _run_sequence(7, "standard", 400):
		if outcome[0]:
			hits += 1
	_check("standart (%%70) 400 atışta yaklaşık %%70 isabet (%d)" % hits, hits >= 240 and hits <= 320, hits)
	var never := 0
	for outcome in _run_sequence(7, "heavy", 50, -100.0):
		if outcome[0]:
			never += 1
	_check("şans 0'a sıkışınca hiç isabet olmaz", never == 0, never)
	var always := 0
	for outcome in _run_sequence(7, "heavy", 50, 100.0):
		if outcome[0]:
			always += 1
	_check("şans 100'e sıkışınca hep isabet olur", always == 50, always)
	_check("seed saatten üretilirse pozitif", RandomService.make_seed_from_clock() >= 1, [])
	# Olay kaydı da aynı seed ile birebir aynı çıkar
	var log_a := _log_for(a)
	var log_b := _log_for(b)
	_check("aynı seed: olay kaydı birebir aynı", log_a.to_json() == log_b.to_json(), [])


func _log_for(outcomes: Array) -> RefCounted:
	var log := EventLog.new()
	for i in outcomes.size():
		log.record(float(i), "uav_tb2", "attack", {"hit": outcomes[i][0], "roll": outcomes[i][1]})
	return log


## Zar eşiği: roll < şans isabet, roll >= şans ıska. Hafif mühimmat şansı %80.
func _test_hit_boundaries() -> void:
	var stub := StubRandom.new()
	var combat := CombatSystem.new(_catalog, stub)
	var target := _make_target("command_center", Vector2(1000, 1000))
	var aircraft := _make_aircraft({"light": 5}, Vector2(1000, 1100))
	aircraft.select_munition("light")
	stub.next_roll = 79.99
	var r: Dictionary = combat.request_attack(aircraft, target)
	_check("zar 79.99 < 80: isabet", r["ok"] and r["hit"] and target.hp == 130, r)
	stub.next_roll = 80.0
	r = combat.request_attack(aircraft, target)
	_check("zar 80.0 = şans: ıska", r["ok"] and not r["hit"] and target.hp == 130, r)
	_check("ıska mühimmat harcar", aircraft.get_ammo("light") == 3, aircraft.get_ammo("light"))
	_check("ıskada hasar 0", r["damage"] == 0, r)
	var calls_before := stub.calls
	aircraft.position = Vector2(1000, 2000)  # menzil dışı
	combat.request_attack(aircraft, target)
	_check("reddedilen atışta zar atılmaz", stub.calls == calls_before, stub.calls)
	combat.hit_modifier = -5.0  # alternatif hava (bulutlu)
	aircraft.position = Vector2(1000, 1100)
	stub.next_roll = 75.0
	r = combat.request_attack(aircraft, target)
	_check("bulutlu (−5): şans 75, zar 75 = ıska", r["ok"] and not r["hit"] and r["hit_chance"] == 75.0, r)
	aircraft.free()
	target.free()


func _test_event_log() -> void:
	var log := EventLog.new()
	log.record(1.234, "uav_tb2", "move_command", {"x": 10.0, "y": 20.0})
	log.record(2.0, "uav_tb2", "attack", {"hit": true})
	log.record(3.0, "depot_01", "target_disabled", {})
	_check("olay sayısı", log.entries.size() == 3, [])
	_check("olay türüne göre sayım", log.count_of("attack") == 1 and log.count_of("yok") == 0, [])
	_check("zaman 0.01'e yuvarlanır", is_equal_approx(float(log.entries[0]["time"]), 1.23), log.entries[0]["time"])
	var path := "user://test_event_log.json"
	_check("kayıt dosyaya yazılır", log.save(path), [])
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check("kayıt geri okunur", typeof(parsed) == TYPE_DICTIONARY and parsed["entries"].size() == 3 and int(parsed["schema_version"]) == 1, [])
	_check("üzerine yazma çalışır", log.save(path), [])
	for entry in parsed["entries"]:
		for key in ["time", "subject", "event", "data"]:
			if not entry.has(key):
				_check("kayıt alanı eksik: %s" % key, false, entry)
