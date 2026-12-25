extends SceneTree
## Otomatik mühimmat seçimi ve hedef çerçevesinin rengi (KURALLAR §169).

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const MunitionChoice := preload("res://scripts/systems/munition_choice.gd")

var _total := 0
var _failed := 0


## Kuralı tek başına sınamak için sahte savaş sistemi: neden ve erişim tablodan okunur.
class FakeCombat extends RefCounted:
	var reasons := {}
	var reaches := {}
	func range_reason(_aircraft: Node2D, _target: Node2D, munition_id := "") -> String:
		return str(reasons.get(munition_id, ""))
	func get_reach(munition_id: String, _target: Node2D = null) -> float:
		return float(reaches.get(munition_id, 0.0))


class FakeAircraft extends Node2D:
	var ammo := {}
	func get_ammo_counts() -> Dictionary:
		return ammo
	func get_ammo(id: String) -> int:
		return int(ammo.get(id, 0))


class FakeTarget extends Node2D:
	var hp := 0


func _init() -> void:
	SaveService.path = "user://choice_save.json"
	load("res://scripts/core/options_service.gd").path = "user://choice_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://choice_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://choice_save.json")
	DirAccess.remove_absolute("user://choice_options.json")
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	var rules: Dictionary = catalog.settings["targeting"]

	# --- Kural: cirit 30 hasar / 5 kredi, tolun 90 / 70, somj 200 / 150 ---
	var combat := FakeCombat.new()
	var aircraft := FakeAircraft.new()
	var target := FakeTarget.new()
	aircraft.ammo = {"somj": 1, "tolun": 2, "cirit": 4}
	target.hp = 30
	_check("tank (30): hepsi atılabilirken yeten en ucuz mühimmat Cirit", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == "cirit",
		MunitionChoice.choose(aircraft, target, combat, catalog, rules))
	combat.reasons = {"cirit": "out_of_range"}
	_check("Cirit menzil dışında: TOLUN seçilir, SOM-J tanka harcanmaz", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == "tolun",
		MunitionChoice.choose(aircraft, target, combat, catalog, rules))
	combat.reasons = {"cirit": "out_of_range", "tolun": "out_of_range"}
	combat.reaches = {"cirit": 600.0, "tolun": 1300.0, "somj": 15000.0}
	_check("hiçbiri atılamıyor: israf olmayanların en uzun erişimlisi (TOLUN)", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == "tolun",
		MunitionChoice.choose(aircraft, target, combat, catalog, rules))
	# Bu irtifada hiç atılamayan mühimmat, erişimi daha uzun olsa da atılabilecek olanın önüne geçmez (§202).
	combat.reasons = {"cirit": "out_of_range", "tolun": "too_low"}
	_check("hiçbiri atılamıyor, TOLUN bu irtifada atılamaz: Cirit seçilir", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == "cirit",
		MunitionChoice.choose(aircraft, target, combat, catalog, rules))
	target.hp = 150
	combat.reasons = {}
	_check("hangar (150): yeten tek mühimmat SOM-J", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == "somj",
		MunitionChoice.choose(aircraft, target, combat, catalog, rules))
	combat.reasons = {"somj": "out_of_range"}
	_check("hiçbiri yetmiyor: atılabilenlerin en hasarlısı (TOLUN)", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == "tolun",
		MunitionChoice.choose(aircraft, target, combat, catalog, rules))
	target.hp = 30
	aircraft.ammo = {"somj": 1}
	combat.reasons = {}
	_check("başka mühimmat yoksa israf sayılan da kullanılır", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == "somj", null)
	aircraft.ammo = {}
	_check("mühimmat yoksa seçim boş, durum 'none'", MunitionChoice.choose(aircraft, target, combat, catalog, rules) == ""
		and MunitionChoice.state(aircraft, target, combat, [""]) == MunitionChoice.NONE, null)
	aircraft.ammo = {"cirit": 2, "tolun": 1}
	combat.reasons = {"cirit": "too_low", "tolun": "out_of_range"}
	_check("durum: atılabilir yeşil, menzil dışı kırmızı, öteki engel sarı", MunitionChoice.state(aircraft, target, combat, ["tolun"]) == MunitionChoice.OUT_OF_RANGE
		and MunitionChoice.state(aircraft, target, combat, ["cirit"]) == MunitionChoice.BLOCKED
		and MunitionChoice.state(aircraft, target, FakeCombat.new(), ["cirit"]) == MunitionChoice.READY, null)
	aircraft.free()
	target.free()

	# --- Görev sahnesi: Akıncı, SOM-J + TOLUN + Cirit ---
	SaveService.load_or_create(catalog)
	SceneFlow.start_mission(self, catalog, {"somj": 1, "tolun": 2, "cirit": 4}, "clear", "girit_strike", "ac_4")
	var scene: Node = null
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null:
		_check("Girit Harekâtı sahnesi açılır", false, null)
		_finish()
		return
	for i in 10:
		await process_frame
	var ac: Node2D = scene._aircraft
	_check("otomatik seçim varsayılan açık, uçakta üç mühimmat", scene.auto_munition and ac.get_ammo_counts().size() == 3, [scene.auto_munition, ac.get_ammo_counts()])
	var s300: Node2D = scene._find_ground_object("s300_south")
	var tank: Node2D = scene._find_ground_object("s300_tanks_w_1")
	ac.select_munition("cirit")
	scene.begin_attack(s300)
	_check("S-300'e atış emri: uzaktan SOM-J seçilir", ac.selected_munition_id == "somj", ac.selected_munition_id)
	_check("ana üsten S-300 menzil dışı: çerçeve kırmızı", scene.target_state(s300) == MunitionChoice.OUT_OF_RANGE, scene.target_state(s300))
	scene.begin_attack(tank)
	_check("tanka atış emri: SOM-J bırakılır", ac.selected_munition_id != "somj", ac.selected_munition_id)
	# Elle seçim o hedef için korunur, başka hedefe emir verilince otomatik seçim döner.
	ac.select_munition("somj")
	scene._hud.munition_picked.emit("somj")
	scene.begin_attack(tank)
	_check("elle seçilen mühimmat aynı hedefte korunur", ac.selected_munition_id == "somj", ac.selected_munition_id)
	var other: Node2D = scene._find_ground_object("s300_tanks_w_2")
	scene.begin_attack(other)
	_check("başka hedefe emir: otomatik seçim döner", ac.selected_munition_id != "somj", ac.selected_munition_id)
	scene.auto_munition = false
	ac.select_munition("cirit")
	scene.begin_attack(s300)
	_check("ayar kapalıyken seçim değişmez", ac.selected_munition_id == "cirit", ac.selected_munition_id)
	scene.auto_munition = true
	var reticle: Control = scene.target_reticle
	_check("çerçeve renkleri veriden okunur; bilinmeyen durumda eski renk", reticle.state_color("ready", Color.BLACK) == Color("5fe08a")
		and reticle.state_color("out_of_range", Color.BLACK) == Color("ff5a47") and reticle.state_color("blocked", Color.BLACK) == Color("ffc04d")
		and reticle.state_color("", Color.BLACK) == Color.BLACK, null)
	for i in 5:
		await process_frame
	var shown: Array = reticle.get_shown()
	_check("her hedef işareti atış durumunu taşır", not shown.is_empty() and shown.all(func(item): return ["ready", "out_of_range", "blocked", "none"].has(item.get("state", ""))),
		shown.map(func(item): return item.get("state", "?")).slice(0, 6))
	# Hedef vurulunca uçak atak dairesinde kalmaz, bulunduğu yerde beklemeye geçer (KURALLAR §202).
	scene.begin_attack(tank)
	ac.phase = ac.Phase.ORBIT
	tank.is_disabled = true
	scene._update_attack(0.1)
	_check("hedef vurulunca atak biter, uçak atak dairesinden çıkar", scene.attack_target == null and not scene.attack_pending
		and ac.phase != ac.Phase.ORBIT and not ac.is_orbiting(), [ac.phase, scene.attack_target])
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute("user://choice_save.json")
	DirAccess.remove_absolute("user://choice_options.json")
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
