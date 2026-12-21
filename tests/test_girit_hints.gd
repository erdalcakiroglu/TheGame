extends SceneTree
## Kilit öğüdü ve boşa atış uyarısı (KURALLAR §138).

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://hints_save.json"
	load("res://scripts/core/options_service.gd").path = "user://hints_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://hints_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://hints_save.json")
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	_check("brifingde alçaktan sızma ve SOM-J anlatılır",
		str(catalog.get_mission("girit_strike").description).contains("SOM-J"), null)
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null:
		_check("Girit Harekâtı sahnesi açılır", false, null)
	else:
		for i in 10:
			await process_frame
		scene.set_process(false)
		var label: Label = scene._hud._message_label
		var patriot: Node2D = scene._find_ground_object("patriot_souda")
		var hint := Texts.t("defense.masking_hint", [patriot.display_name])
		scene.altitude.set_level(1)
		scene._reveal_locker("patriot_souda")
		_check("alçakta kilit öğüdü yazılmaz", label.text != hint, label.text)
		scene.altitude.set_level(3)
		scene._reveal_locker("tor_tympaki")
		_check("kısa menzilli Tor için öğüt yazılmaz", not label.text.contains("Tor"), label.text)
		scene._reveal_locker("patriot_souda")
		_check("yüksekte Patriot kilidi alçalmayı öğütler", label.text == hint, label.text)

		var warning := Texts.t("attack.inbound", [patriot.display_name])
		scene._combat._in_flight.append({"left": 90.0, "damage": 30, "target": patriot, "result": {}})
		scene.begin_attack(patriot)
		_check("yoldaki hasar yetmiyorsa uyarı yok", label.text != warning, label.text)
		scene._combat._in_flight.append({"left": 90.0, "damage": 200, "target": patriot, "result": {}})
		scene.attack_target = null
		scene.begin_attack(patriot)
		_check("yeterli mühimmat yoldayken ilk tıklama uyarır, atış yapmaz",
			label.text == warning and scene.attack_target == null, label.text)
		scene.begin_attack(patriot)
		_check("ikinci tıklama atışa geçer", label.text != warning, label.text)
		scene._combat._in_flight.clear()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
