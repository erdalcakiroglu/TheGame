extends RefCounted
## Ekranlar arası geçiş: menü → hazırlık → görev (→ sonuç). Sahneler birbirini doğrudan preload etmez
## (döngüsel bağımlılığı önlemek için çalışma anında yüklenir). Veri, geçişte sahne özellikleriyle taşınır.

const MENU_PATH := "res://scenes/main/main_menu.tscn"
const PREPARATION_PATH := "res://scenes/preparation/preparation_screen.tscn"
const BASE_PATH := "res://scenes/base/base_screen.tscn"


## Mevcut sahneyi kaldırıp yenisini ekler ve geçerli sahne yapar (kare sonunda, güvenli biçimde).
static func switch_to(tree: SceneTree, new_scene: Node) -> void:
	var old := tree.current_scene
	tree.root.add_child.call_deferred(new_scene)
	tree.set_deferred("current_scene", new_scene)
	if old != null:
		old.queue_free()


static func go_to_menu(tree: SceneTree) -> void:
	switch_to(tree, (load(MENU_PATH) as PackedScene).instantiate())


static func go_to_base(tree: SceneTree, catalog: RefCounted = null) -> void:
	var base: Node = (load(BASE_PATH) as PackedScene).instantiate()
	base.catalog = catalog
	switch_to(tree, base)


## Yüklenmiş kataloğu verirseniz hazırlık ekranı yeniden yüklemez. aircraft_uid: hangardan seçilen uçak.
static func go_to_preparation(tree: SceneTree, catalog: RefCounted = null, mission_id := "", aircraft_uid := "",
		difficulty_id := "") -> void:
	var prep: Node = (load(PREPARATION_PATH) as PackedScene).instantiate()
	prep.catalog = catalog
	prep.mission_id = mission_id
	prep.aircraft_uid = aircraft_uid
	prep.difficulty_id = difficulty_id
	switch_to(tree, prep)


const MISSION_PATH := "res://scenes/mission/mission_scene.tscn"
const RESULTS_PATH := "res://scenes/results/results_screen.tscn"
const MISSION_3D_PATH := "res://scenes/mission/mission_scene_3d.tscn"
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")

## 2D testleri kapatır; oyunda açıktır.
static var allow_3d := true


## Görev data/view3d.json › missions listesindeyse ve 3D bu bilgisayarda açılabiliyorsa 3D sahne.
static func mission_scene_path(mission_id: String) -> String:
	if not allow_3d or not (ViewSettings.read().get("missions", []) as Array).has(mission_id):
		return MISSION_PATH
	if not ViewSettings.is_supported():
		push_warning("3D açılamadı (Terrain3D eklentisi veya dokular yok); görev 2D açılıyor.")
		return MISSION_PATH
	return MISSION_3D_PATH


## Yeni görev başlatır (hazırlık ekranından veya "tekrar dene" ile). Her görev yeni bir sahne örneğidir.
static func start_mission(tree: SceneTree, catalog: RefCounted, loadout: Dictionary, weather_id: String, mission_id := "",
		aircraft_uid := "", difficulty_id := "") -> void:
	var mission: Node = (load(mission_scene_path(mission_id)) as PackedScene).instantiate()
	mission.catalog = catalog
	mission.loadout = loadout.duplicate()
	mission.weather_id = weather_id
	mission.mission_id = mission_id
	mission.aircraft_uid = aircraft_uid
	mission.difficulty_id = difficulty_id
	switch_to(tree, mission)


static func go_to_results(tree: SceneTree, result: Dictionary, catalog: RefCounted, loadout: Dictionary, weather_id: String) -> void:
	var screen: Node = (load(RESULTS_PATH) as PackedScene).instantiate()
	screen.result = result
	screen.catalog = catalog
	screen.loadout = loadout.duplicate()
	screen.weather_id = weather_id
	switch_to(tree, screen)
