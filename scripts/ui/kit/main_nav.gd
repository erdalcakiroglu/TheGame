extends RefCounted
## Üs ekranlarının ortak yan menüsü (KURALLAR §143): Komuta Merkezi ve alt ekranları aynı menüyü gösterir;
## menüden bir ekrana doğrudan geçilir. Yalnız gezinmedir, oyun durumunu değiştirmez.

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")

## Menü: kimlik, ikon. "hangar": Hangar'ı bu filtreyle açar; "logistics": Tedarik ve Bakım ekranını, "records":
## Kayıtlar ekranını bu sekmeyle açar.
const NAV := [
	{"id": "overview", "icon": "overview"},
	{"id": "hangar", "icon": "hangar", "hangar": "all"},
	{"id": "missions", "icon": "mission"},
	{"id": "maintenance", "icon": "maintenance", "logistics": "maintenance"},
	{"id": "market", "icon": "market", "logistics": "market"},
	{"id": "history", "icon": "history", "records": "history"},
	{"id": "stats", "icon": "stats", "records": "stats"},
	{"id": "settings", "icon": "settings"},
]


## Menüyü kabuğa ekler ve `current` girdisini seçili gösterir. `local(id) -> bool` true dönerse seçim ekranın
## kendi içinde işlenmiştir (ör. sekme değişimi). Geçmiş yokken İstatistik gizlidir (gösterecek veri yok).
static func attach(shell: Control, catalog: RefCounted, current: String, has_history: bool, local := Callable()) -> void:
	for item in NAV:
		shell.add_nav(item["id"], Texts.t("cc.nav_" + item["id"]), item["icon"])
	shell.get_nav_button("stats").visible = has_history
	shell.select_nav(current)
	shell.nav_selected.connect(func(id: String):
		if local.is_valid() and local.call(id):
			return
		if id != current:
			open(shell.get_tree(), catalog, id))


static func open(tree: SceneTree, catalog: RefCounted, id: String) -> void:
	for item in NAV:
		if item["id"] != id:
			continue
		if item.has("hangar"):
			SceneFlow.go_to_hangar(tree, catalog, "", item["hangar"])
		elif item.has("logistics"):
			SceneFlow.go_to_logistics(tree, catalog, item["logistics"])
		elif item.has("records"):
			SceneFlow.go_to_records(tree, catalog, item["records"])
		elif id == "missions":
			SceneFlow.go_to_mission_center(tree, catalog)
		else:   # Genel Bakış; Ayarlar Komuta Merkezi'nde açılır
			SceneFlow.go_to_base(tree, catalog, "settings" if id == "settings" else "")
		return
