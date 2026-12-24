extends "res://scripts/view3d/base_part_view.gd"
## Kendi rotasında dolaşan gemi hedefi (KURALLAR §123): model görünümün çocuğudur, konumu ve batışı
## `naval_traffic.gd` verir. Efektler üs parçaları gibi küçültülmüş katmanda çizilir. Oyun durumunu değiştirmez.


const DECK_SHARE := 0.05   # güverte yüksekliği / gemi boyu (çizim ölçeğinde)
## Hasar durumuna göre yangın noktalarının şiddeti (1 duman, 2 alev, 3 büyük alev): sağlam, hafif, orta, ağır, batık.
const FIRE_LEVELS := [[], [3, 2], [3, 3, 2], [3, 3, 3], [3, 2, 2]]

var _shown_nav := ""


func setup_ship(ground_object: Node2D, hull: Node3D, size: float, effects: Node3D, effects_scale: float, metre: float) -> void:
	target = ground_object
	_effects = effects
	_effects_scale = effects_scale
	_metre = metre
	_span = size
	_top = size * DECK_SHARE / 0.6   # nişan ve yangın noktası güvertede (yoksa boyun %30'u kadar yukarıda, havada kalır)
	_kind = "ships"
	_model = hull
	_nodes = [hull]
	add_child(hull)
	_make_label(size)
	label.position = Vector3(0, size * 0.35 + LABEL_GAP_M * _metre, 0)
	visible = false
	show_damage(target.get_state_index(), target.hp)


## Gemide yangın (KURALLAR §183, §187): hasar arttıkça güvertede daha çok noktada yanar. Hafif hasarda iki alev
## (biri büyük), orta hasarda üç nokta (ikisi büyük alev), ağır hasarda üç büyük alev; batarken üç nokta. Noktalar
## gemiyle birlikte gider; limana dönen gemi de yanarak döner.
func update(_game_delta: float) -> void:
	visible = target.visible
	if str(target.nav_mode) != _shown_nav:
		show_damage(shown_state, shown_hp)
	if shown_state < 1 or not is_inside_tree() or _effects.fire.is_empty():
		if shown_state >= 2 and is_inside_tree():
			_effects.set_smoke(target.instance_id, get_aim_point() / _effects_scale, shown_state - 1, _effects.fire_scale_for(get_view_size()))
		return
	var levels: Array = FIRE_LEVELS[mini(shown_state, FIRE_LEVELS.size() - 1)]
	var points: Array = _effects.fire["ship_fire_points"]
	var size: float = _effects.fire_scale_for(get_view_size(), "ship_fire_share", "ship_fire_max_scale")
	var along := Vector3(target.facing.x, 0, target.facing.y) * _span
	for i in mini(levels.size(), points.size()):
		var key: String = target.instance_id if i == 0 else "%s#%d" % [target.instance_id, i]
		_effects.set_smoke(key, (get_aim_point() + along * float(points[i])) / _effects_scale, int(levels[i]), size)


## Hasarlı geminin durumu hedef yazısına eklenir: limana dönüyor, limanda onarımda, hareketsiz (§183).
func show_damage(state_index: int, hp: int) -> void:
	super(state_index, hp)
	_shown_nav = str(target.nav_mode)
	if hp > 0 and _shown_nav != "":
		label.text += " · " + Texts.t("navy.nav_" + _shown_nav)


## Gemi kararır; yana yatıp batması konumla birlikte `naval_traffic.gd`'de.
func _wreck() -> void:
	_wrecked = true
	var burnt := Models.material(BURNT, 1.0)
	for mesh: MeshInstance3D in _meshes():
		mesh.material_override = burnt
