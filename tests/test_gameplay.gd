extends SceneTree
## Ekipman yükleme, atış kuralları ve metin dosyası testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_gameplay.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const Texts := preload("res://scripts/core/texts.gd")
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
	_test_attack_rules()
	_test_each_munition_class()
	_test_texts()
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
	var expected := {"light": [20, 80, 1], "standard": [40, 70, 2], "heavy": [70, 55, 3]}
	for id in expected:
		var s: Dictionary = _catalog.get_munition(id)["game_stats"]
		var got := [int(s["damage"]), int(s["base_hit_chance"]), int(s["capacity_cost"])]
		_check("KURALLAR §3 değerleri: %s" % id, got == expected[id], got)


func _make_aircraft(loadout: Dictionary, at: Vector2) -> Node2D:
	var a: Node2D = AircraftScene.instantiate()
	a.setup(_catalog.get_aircraft("uav_01"), at, Vector2(2048, 2048))
	a.set_loadout(loadout)
	return a


func _make_target(target_id: String, at: Vector2) -> Node2D:
	var t: Node2D = GroundObjectScene.instantiate()
	t.setup("t_" + target_id, _catalog.get_ground_target(target_id), at)
	return t


func _test_attack_rules() -> void:
	var combat := CombatSystem.new(_catalog)
	var target := _make_target("command_center", Vector2(1000, 1000))
	var aircraft := _make_aircraft({"light": 1, "standard": 1}, Vector2(1000, 1100))
	var r := combat.request_attack(aircraft, target)
	_check("mühimmat seçilmeden atış reddedilir", not r["ok"] and r["reason"] == "no_munition_selected", r)
	_check("seçilmeyen yükleme: mühimmat yoksa seçilemez", not aircraft.select_munition("heavy"), [])
	aircraft.select_munition("light")
	aircraft.position = Vector2(1000, 1000 + 251)
	r = combat.request_attack(aircraft, target)
	_check("menzil dışı (251) reddedilir", not r["ok"] and r["reason"] == "out_of_range", r)
	_check("reddedilen atış mühimmat harcamaz", aircraft.get_ammo("light") == 1 and target.hp == 150, [])
	aircraft.position = Vector2(1000, 1000 + 250)
	r = combat.request_attack(aircraft, target)
	_check("tam menzilde (250) atış olur", r["ok"], r)
	_check("hafif hasar 20 uygulanır", target.hp == 130, target.hp)
	_check("mühimmat 1 azalır", aircraft.get_ammo("light") == 0, aircraft.get_ammo("light"))
	_check("biten mühimmatın seçimi kalkar", aircraft.selected_munition_id == "", aircraft.selected_munition_id)
	aircraft.select_munition("light")
	_check("biten mühimmat seçilemez", aircraft.selected_munition_id == "", [])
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
	var combat := CombatSystem.new(_catalog)
	for munition in _catalog.get_all_munitions():
		var id: String = munition["id"]
		var damage := int(munition["game_stats"]["damage"])
		var target := _make_target("command_center", Vector2(1000, 1000))
		var aircraft := _make_aircraft({id: 1}, Vector2(1000, 1100))
		aircraft.select_munition(id)
		var r := combat.request_attack(aircraft, target)
		_check("%s: atış başarılı" % id, r["ok"], r)
		_check("%s: hasar kataloğa göre (%d)" % [id, damage], target.hp == 150 - damage and r["damage"] == damage, target.hp)
		_check("%s: bir mühimmat harcanır" % id, aircraft.get_ammo(id) == 0, [])
		aircraft.free()
		target.free()
	# Hedefin devre dışı kalması sonuçta bildirilir
	var radar := _make_target("radar", Vector2(500, 500))  # 60 can
	var plane := _make_aircraft({"heavy": 1}, Vector2(500, 600))
	plane.select_munition("heavy")
	var res := combat.request_attack(plane, radar)
	_check("ağır (70) radarı (60) devre dışı bırakır", res["ok"] and res["target_disabled"] and radar.is_disabled, res)
	plane.free()
	radar.free()


func _test_texts() -> void:
	_check("tr dil dosyası yüklenir", Texts.load_locale("tr") == "", [])
	_check("var olan anahtar çevrilir", Texts.t("prep.start") == "Görevi Başlat", Texts.t("prep.start"))
	_check("argüman yerleşir", Texts.t("prep.capacity", [2, 3]) == "Kapasite: 2 / 3", Texts.t("prep.capacity", [2, 3]))
	_check("eksik anahtar görünür kalır", Texts.t("yok.anahtar") == "[yok.anahtar]", [])
	_check("olmayan dil hata verir", Texts.load_locale("xx") != "", [])
	Texts.load_locale("tr")
	for key in ["attack.hit", "attack.out_of_range", "attack.no_ammo", "attack.no_munition_selected", "attack.target_disabled", "attack.target_destroyed", "move.rejected", "state.ready", "state.moving"]:
		_check("metin anahtarı var: %s" % key, Texts.has_key(key), [])


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
