extends RefCounted
## Ekranlar arası geçiş: menü → hazırlık → görev (→ sonuç). Sahneler birbirini doğrudan preload etmez
## (döngüsel bağımlılığı önlemek için çalışma anında yüklenir). Veri, geçişte sahne özellikleriyle taşınır.

const OptionsService := preload("res://scripts/core/options_service.gd")
const ScreenFade := preload("res://scripts/ui/kit/screen_fade.gd")
const MENU_PATH := "res://scenes/main/main_menu.tscn"
const MENU_V2_PATH := "res://scenes/main/main_menu_v2.tscn"   # 2.0 yeni arayüz (UI-02)
const PREPARATION_PATH := "res://scenes/preparation/preparation_screen.tscn"
const BRIEFING_PATH := "res://scenes/preparation/briefing_screen.tscn"   # 2.0 yeni arayüz (UI-06)
const BASE_PATH := "res://scenes/base/base_screen.tscn"
const HANGAR_PATH := "res://scenes/base/hangar_screen.tscn"   # 2.0 yeni arayüz (UI-04)
const COMMAND_CENTER_PATH := "res://scenes/base/command_center.tscn"   # 2.0 yeni arayüz (UI-03)
const MISSION_CENTER_PATH := "res://scenes/base/mission_center.tscn"   # 2.0 yeni arayüz (UI-05)
const RECORDS_PATH := "res://scenes/base/records_screen.tscn"   # 2.0 yeni arayüz (UI-08): geçmiş ve istatistik
const LOGISTICS_PATH := "res://scenes/base/logistics_screen.tscn"   # 2.0 yeni arayüz (UI-09): tedarik ve bakım


## Mevcut sahneyi kaldırıp yenisini ekler ve geçerli sahne yapar (kare sonunda, güvenli biçimde).
## Yeni arayüzde yeni ekran kısa bir solmayla açılır (UI-10); geçiş girdiyi engellemez ve gecikme eklemez.
static func switch_to(tree: SceneTree, new_scene: Node) -> void:
	var old := tree.current_scene
	tree.root.add_child.call_deferred(new_scene)
	tree.set_deferred("current_scene", new_scene)
	if old != null:
		old.queue_free()
	if uses_transitions():
		ScreenFade.play(tree)


## Ekran geçişi yalnız yeni arayüzde ve "Hareketi azalt" kapalıyken.
static func uses_transitions() -> bool:
	return OptionsService.load_ui_style() == "modern" and not OptionsService.load_reduced_motion()


## Seçeneklerdeki arayüz stiline göre ana menü sahnesi.
static func menu_path() -> String:
	return MENU_V2_PATH if OptionsService.load_ui_style() == "modern" else MENU_PATH


static func go_to_menu(tree: SceneTree) -> void:
	switch_to(tree, (load(menu_path()) as PackedScene).instantiate())


## Seçili arayüze göre üs: yeni arayüzde Komuta Merkezi, klasikte eski üs ekranı.
static func base_path() -> String:
	return COMMAND_CENTER_PATH if OptionsService.load_ui_style() == "modern" else BASE_PATH


static func go_to_base(tree: SceneTree, catalog: RefCounted = null) -> void:
	_open_base(tree, base_path(), catalog)


## Hangar (2.0, UI-04): filo kartları ve 3D önizleme. aircraft_uid seçili gelir; filter_id: all | ready | maintenance.
static func go_to_hangar(tree: SceneTree, catalog: RefCounted = null, aircraft_uid := "", filter_id := "all") -> void:
	var hangar: Node = (load(HANGAR_PATH) as PackedScene).instantiate()
	hangar.catalog = catalog
	hangar.aircraft_uid = aircraft_uid
	hangar.filter_id = filter_id
	switch_to(tree, hangar)


## Görev Merkezi (2.0, UI-05): görev kartları; mission_id seçili gelir. Seçim yalnız hazırlığı açar.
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


## Eski üs ekranı (hangar, sipariş, geçmiş): klasik arayüzün üssü. Yeni arayüz artık bu ekranı açmaz.
static func go_to_classic_base(tree: SceneTree, catalog: RefCounted = null) -> void:
	_open_base(tree, BASE_PATH, catalog)


static func _open_base(tree: SceneTree, path: String, catalog: RefCounted) -> void:
	var base: Node = (load(path) as PackedScene).instantiate()
	base.catalog = catalog
	switch_to(tree, base)


## Seçili arayüze göre görev hazırlığı: yeni arayüzde Görev Hazırlığı (UI-06), klasikte eski hazırlık ekranı.
static func preparation_path() -> String:
	return BRIEFING_PATH if OptionsService.load_ui_style() == "modern" else PREPARATION_PATH


## Yüklenmiş kataloğu verirseniz hazırlık ekranı yeniden yüklemez. aircraft_uid: hangardan seçilen uçak.
## origin: geri düğmesinin döneceği ekran ("missions" | "hangar" | boş: üs); yalnız yeni ekran kullanır.
static func go_to_preparation(tree: SceneTree, catalog: RefCounted = null, mission_id := "", aircraft_uid := "",
		difficulty_id := "", origin := "") -> void:
	var prep: Node = (load(preparation_path()) as PackedScene).instantiate()
	prep.catalog = catalog
	prep.mission_id = mission_id
	prep.aircraft_uid = aircraft_uid
	prep.difficulty_id = difficulty_id
	prep.set("origin", origin)   # eski ekranda bu alan yoktur
	switch_to(tree, prep)


const MISSION_PATH := "res://scenes/mission/mission_scene.tscn"
const RESULTS_PATH := "res://scenes/results/results_screen.tscn"
const DEBRIEFING_PATH := "res://scenes/results/debriefing_screen.tscn"   # 2.0 yeni arayüz (UI-08)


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
	switch_to(tree, mission)


## Seçili arayüze göre sonuç ekranı: yeni arayüzde Görev Sonucu (UI-08), klasikte eski sonuç paneli.
static func results_path() -> String:
	return DEBRIEFING_PATH if OptionsService.load_ui_style() == "modern" else RESULTS_PATH


## Sonuç ekranı yalnız sonucu gösterir; ödül ve kayıt görev sahnesinde bir kez işlenmiştir.
static func go_to_results(tree: SceneTree, result: Dictionary, catalog: RefCounted, loadout: Dictionary, weather_id: String) -> void:
	var screen: Node = (load(results_path()) as PackedScene).instantiate()
	screen.result = result
	screen.catalog = catalog
	screen.loadout = loadout.duplicate()
	screen.weather_id = weather_id
	switch_to(tree, screen)
