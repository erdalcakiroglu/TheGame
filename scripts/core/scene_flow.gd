extends RefCounted
## Ekranlar arası geçiş: menü → hazırlık → görev (→ sonuç). Sahneler birbirini doğrudan preload etmez
## (döngüsel bağımlılığı önlemek için çalışma anında yüklenir). Veri, geçişte sahne özellikleriyle taşınır.

const MENU_PATH := "res://scenes/main/main_menu.tscn"
const PREPARATION_PATH := "res://scenes/preparation/preparation_screen.tscn"


## Mevcut sahneyi kaldırıp yenisini ekler ve geçerli sahne yapar (kare sonunda, güvenli biçimde).
static func switch_to(tree: SceneTree, new_scene: Node) -> void:
	var old := tree.current_scene
	tree.root.add_child.call_deferred(new_scene)
	tree.set_deferred("current_scene", new_scene)
	if old != null:
		old.queue_free()


static func go_to_menu(tree: SceneTree) -> void:
	switch_to(tree, (load(MENU_PATH) as PackedScene).instantiate())


## Yüklenmiş kataloğu verirseniz hazırlık ekranı yeniden yüklemez.
static func go_to_preparation(tree: SceneTree, catalog: RefCounted = null) -> void:
	var prep: Node = (load(PREPARATION_PATH) as PackedScene).instantiate()
	prep.catalog = catalog
	switch_to(tree, prep)
