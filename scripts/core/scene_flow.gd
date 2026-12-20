extends RefCounted
## Ekranlar arası geçiş: menü → hazırlık → görev (→ sonuç). Sahneler birbirini doğrudan preload etmez
## (döngüsel bağımlılığı önlemek için çalışma anında yüklenir). Veri, geçişte sahne özellikleriyle taşınır.

const OptionsService := preload("res://scripts/core/options_service.gd")
const ScreenFade := preload("res://scripts/ui/kit/screen_fade.gd")
const LoadingOverlay := preload("res://scripts/ui/kit/loading_overlay.gd")
const Texts := preload("res://scripts/core/texts.gd")
const LOADING_FRAMES := 2   # yükleme ekranı çizilsin diye sahne kurulmadan önce beklenen kare
const MENU_PATH := "res://scenes/main/main_menu.tscn"   # oyunun ana sahnesi
const BRIEFING_PATH := "res://scenes/preparation/briefing_screen.tscn"   # görev hazırlığı
const HANGAR_PATH := "res://scenes/base/hangar_screen.tscn"
const COMMAND_CENTER_PATH := "res://scenes/base/command_center.tscn"   # üs
const MISSION_CENTER_PATH := "res://scenes/base/mission_center.tscn"
const RECORDS_PATH := "res://scenes/base/records_screen.tscn"   # geçmiş ve istatistik
const LOGISTICS_PATH := "res://scenes/base/logistics_screen.tscn"   # tedarik ve bakım


## Mevcut sahneyi kaldırıp yenisini ekler ve geçerli sahne yapar (kare sonunda, güvenli biçimde).
## Yeni ekran kısa bir solmayla açılır (UI-10); geçiş girdiyi engellemez ve gecikme eklemez.
static func switch_to(tree: SceneTree, new_scene: Node) -> void:
	var old := tree.current_scene
	tree.root.add_child.call_deferred(new_scene)
	tree.set_deferred("current_scene", new_scene)
	if old != null:
		old.queue_free()
	if uses_transitions():
		ScreenFade.play(tree)


## Kurulması uzun süren sahneye (görev) geçiş: önce yükleme ekranı çizilir, sonra sahne kurulur (KURALLAR §81).
## Sahne ağaca girerken oyun birkaç saniye yanıt vermez; yükleme ekranı o sırada görünür kalır.
static func switch_with_loading(tree: SceneTree, new_scene: Node, detail := "") -> void:
	var previous: Node = tree.root.get_node_or_null(LoadingOverlay.NODE_NAME)
	if previous != null:   # üst üste başlatma: ilk geçiş sürüyor
		new_scene.free()
		return
	var overlay: CanvasLayer = LoadingOverlay.make(Texts.t("loading.mission"), detail)
	tree.root.add_child(overlay)
	for i in LOADING_FRAMES:
		await tree.process_frame
	var old := tree.current_scene
	tree.root.add_child(new_scene)
	tree.current_scene = new_scene
	if old != null:
		old.queue_free()
	overlay.queue_free()
	if uses_transitions():
		ScreenFade.play(tree)


## Ekran geçişi "Hareketi azalt" kapalıyken.
static func uses_transitions() -> bool:
	return not OptionsService.load_reduced_motion()


static func go_to_menu(tree: SceneTree) -> void:
	switch_to(tree, (load(MENU_PATH) as PackedScene).instantiate())


## Üs: Komuta Merkezi.
static func go_to_base(tree: SceneTree, catalog: RefCounted = null, open_panel := "") -> void:
	var base: Node = (load(COMMAND_CENTER_PATH) as PackedScene).instantiate()
	base.catalog = catalog
	base.open_panel = open_panel
	switch_to(tree, base)


## Hangar (2.0, UI-04): filo kartları ve 3D önizleme. aircraft_uid seçili gelir; filter_id: all | ready | maintenance.
static func go_to_hangar(tree: SceneTree, catalog: RefCounted = null, aircraft_uid := "", filter_id := "all") -> void:
	var hangar: Node = (load(HANGAR_PATH) as PackedScene).instantiate()
	hangar.catalog = catalog
	hangar.aircraft_uid = aircraft_uid
	hangar.filter_id = filter_id
	switch_to(tree, hangar)


## Görev Merkezi (2.0, UI-05): görev kartları; mission_id seçili gelir. Seçim yalnız hazırlığı açar.
## Harita inceleme ve serbest uçuş sahnesi; map_id boşsa ilk kurulu paket haritası açılır.
static func explore_map(tree: SceneTree, catalog: RefCounted, selected := "", from_menu := false, map_id := "") -> void:
	var island: Node = load("res://scenes/mission/map_explorer.tscn").instantiate()
	island.catalog = catalog
	island.map_id = map_id if not map_id.is_empty() else catalog.packages.first_map_id()
	island.from_menu = from_menu
	island.return_selection = selected
	switch_with_loading(tree, island, Texts.t("explore.explore", [catalog.get_map(island.map_id).get("display_name", "")]))


static func go_to_mission_center(tree: SceneTree, catalog: RefCounted = null, mission_id := "") -> void:
	var center: Node = (load(MISSION_CENTER_PATH) as PackedScene).instantiate()
	center.catalog = catalog
	center.mission_id = mission_id
	switch_to(tree, center)


## Görev kayıtları (2.0, UI-08): tab_id "history" (geçmiş ve en iyi puanlar) | "stats" (geçmişten istatistik).
static func go_to_records(tree: SceneTree, catalog: RefCounted = null, tab_id := "history") -> void:
	var records: Node = (load(RECORDS_PATH) as PackedScene).instantiate()
	records.catalog = catalog
	records.tab_id = tab_id
	switch_to(tree, records)


## Tedarik ve Bakım (2.0, UI-09): tab_id "market" (uçak siparişi) | "maintenance" (bakımdaki uçaklar);
## type_id: tedarikte seçili gelen uçak tipi (boşsa başlangıç tipi).
static func go_to_logistics(tree: SceneTree, catalog: RefCounted = null, tab_id := "market", type_id := "") -> void:
	var screen: Node = (load(LOGISTICS_PATH) as PackedScene).instantiate()
	screen.catalog = catalog
	screen.tab_id = tab_id
	screen.type_id = type_id
	switch_to(tree, screen)


## Yüklenmiş kataloğu verirseniz hazırlık ekranı yeniden yüklemez. aircraft_uid: hangardan seçilen uçak.
## origin: geri düğmesinin döneceği ekran ("missions" | "hangar" | boş: üs).
static func go_to_preparation(tree: SceneTree, catalog: RefCounted = null, mission_id := "", aircraft_uid := "",
		difficulty_id := "", origin := "") -> void:
	var prep: Node = (load(BRIEFING_PATH) as PackedScene).instantiate()
	prep.catalog = catalog
	prep.mission_id = mission_id
	prep.aircraft_uid = aircraft_uid
	prep.difficulty_id = difficulty_id
	prep.origin = origin
	switch_to(tree, prep)


const MISSION_PATH := "res://scenes/mission/mission_scene.tscn"
const DEBRIEFING_PATH := "res://scenes/results/debriefing_screen.tscn"   # görev sonucu


## Yeni görev başlatır (hazırlık ekranından veya "tekrar dene" ile). Her görev yeni bir sahne örneğidir.
static func start_mission(tree: SceneTree, catalog: RefCounted, loadout: Dictionary, weather_id: String, mission_id := "",
		aircraft_uid := "", difficulty_id := "") -> void:
	var mission: Node = (load(MISSION_PATH) as PackedScene).instantiate()
	mission.catalog = catalog
	mission.loadout = loadout.duplicate()
	mission.weather_id = weather_id
	mission.mission_id = mission_id
	mission.aircraft_uid = aircraft_uid
	mission.difficulty_id = difficulty_id
	switch_with_loading(tree, mission, _mission_name(catalog, mission_id))


static func _mission_name(catalog: RefCounted, mission_id: String) -> String:
	return str(catalog.get_mission(mission_id).get("display_name", "")) if catalog != null else ""


## Askıya alınmış görevi kaldığı yerden açar (SAVE-01). save: MissionSaveService.read()["data"].
static func resume_mission(tree: SceneTree, catalog: RefCounted, save: Dictionary) -> void:
	var setup: Dictionary = save["setup"]
	var mission: Node = (load(MISSION_PATH) as PackedScene).instantiate()
	mission.catalog = catalog
	mission.loadout = {}
	for munition_id in setup["loadout"]:
		mission.loadout[str(munition_id)] = int(setup["loadout"][munition_id])
	mission.weather_id = str(setup["weather_id"])
	mission.mission_id = str(setup["mission_id"])
	mission.aircraft_uid = str(setup["aircraft_uid"])
	mission.difficulty_id = str(setup["difficulty_id"])
	mission.resume_data = save
	switch_with_loading(tree, mission, _mission_name(catalog, mission.mission_id))


## Sonuç ekranı yalnız sonucu gösterir; ödül ve kayıt görev sahnesinde bir kez işlenmiştir.
static func go_to_results(tree: SceneTree, result: Dictionary, catalog: RefCounted, loadout: Dictionary, weather_id: String) -> void:
	var screen: Node = (load(DEBRIEFING_PATH) as PackedScene).instantiate()
	screen.result = result
	screen.catalog = catalog
	screen.loadout = loadout.duplicate()
	screen.weather_id = weather_id
	switch_to(tree, screen)
