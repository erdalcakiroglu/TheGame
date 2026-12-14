extends SceneTree
## Eğitim görevleri (KURALLAR §78): altı eğitim görevi sunulur, kariyer görevleri kapalıdır; eğitimler sırayla açılır;
## Görev Merkezi adımları açık liste olarak gösterir ve kilitli görevi hazırlatmaz. Gerçek kayda dokunmaz.
## Çalıştırma: godot --headless --path . --script tests/test_training.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")

const SAVE := "user://test_training_save.json"
const OPTIONS := "user://test_training_options.json"
const ORDER := ["training_flight", "training_recon", "training_strike", "training_standoff", "training_defense", "training_graduation"]

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale(_catalog.language)
	var available: Array = _catalog.get_available_missions().map(func(m): return str(m["id"]))
	_check("yalnız altı eğitim görevi sunulur, sırayla", available == ORDER, available)
	_check("kariyer görevleri katalogda durur (14)", _catalog.get_all_missions().size() == 20
		and not _catalog.get_mission("first_sortie").is_empty(), _catalog.get_all_missions().size())
	_check("her eğitimin adım listesi var", ORDER.all(func(id):
		return (_catalog.get_mission(id).get("steps", []) as Array).size() >= 4), null)
	_check("ilk eğitim açık, ikincisi kilitli", _catalog.is_mission_open(ORDER[0], {})
		and _catalog.mission_requirement(ORDER[1], {}) == ORDER[0] and not _catalog.is_mission_open(ORDER[1], {}), null)
	_check("önceki tamamlanınca sıradaki açılır", _catalog.is_mission_open(ORDER[1], {ORDER[0]: 150})
		and not _catalog.is_mission_open(ORDER[2], {ORDER[0]: 150}), null)
	_check("kapalı kategorideki görev açık sayılmaz", not _catalog.is_mission_open("first_sortie", {}), null)
	_check("ilk iki eğitim keşif (mühimmatsız), sonrakiler taarruz", ORDER.map(func(id): return str(_catalog.get_mission(id)["objective"]))
		== ["recon", "recon", "strike", "strike", "strike", "strike"], null)
	var bad := CatalogLoader.new()
	bad.load_all()
	_check("ayar yoksa bütün görevler sunulur", (func():
		bad.settings.erase("mission_settings")
		return bad.get_available_missions().size() == 20).call(), null)
	await _mission_center()
	await _briefing()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


func _open(state: RefCounted, mission_id := "") -> Node:
	SaveService.save(state)
	SceneFlow.go_to_mission_center(self, _catalog, mission_id)
	for i in 3:
		await process_frame
	return current_scene


func _mission_center() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	var screen: Node = await _open(state)
	_check("Görev Merkezi: altı kart, ilk eğitim seçili", screen.cards.keys() == ORDER and screen.mission_id == ORDER[0],
		[screen.cards.keys(), screen.mission_id])
	_check("adımlar açık liste olarak yazılır", screen.description_label.text.contains(Texts.t("mission_center.steps_title"))
		and screen.description_label.text.contains("1. ") and screen.description_label.text.contains("5. "), screen.description_label.text)
	_check("açık görev hazırlanabilir", not screen.prepare_button.disabled, screen.prepare_button.get_block_reason())
	screen.select(ORDER[1])
	_check("kilitli görev hazırlanamaz, neden yazılır", screen.prepare_button.disabled and screen.prepare_button.get_block_reason()
		== Texts.t("mission_center.locked_reason", [str(_catalog.get_mission(ORDER[0])["display_name"])]), screen.prepare_button.get_block_reason())
	screen._on_prepare()
	await process_frame
	_check("kilitli görevde hazırlık açılmaz", current_scene == screen, current_scene.scene_file_path)
	state.best_scores[ORDER[0]] = 150
	screen = await _open(state)
	_check("ilk eğitim tamamlanınca sıradaki seçili ve açık", screen.mission_id == ORDER[1] and not screen.prepare_button.disabled, screen.mission_id)


func _briefing() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.best_scores[ORDER[0]] = 150
	SaveService.save(state)
	SceneFlow.go_to_preparation(self, _catalog, "first_sortie", "", "", "missions")   # kapalı görev istenirse
	for i in 4:
		await process_frame
	var prep: Node = current_scene
	var listed: Array = []
	for i in prep.mission_picker.item_count:
		listed.append(str(prep.mission_picker.get_item_metadata(i)))
	_check("hazırlık yalnız açık eğitimleri listeler", listed == [ORDER[0], ORDER[1]], listed)
	_check("kapalı görev yerine sıradaki eğitim seçilir", prep.mission_id == ORDER[1], prep.mission_id)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
