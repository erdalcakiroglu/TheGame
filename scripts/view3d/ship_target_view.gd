extends "res://scripts/view3d/base_part_view.gd"
## Kendi rotasında dolaşan gemi hedefi (KURALLAR §123): model görünümün çocuğudur, konumu ve batışı
## `naval_traffic.gd` verir. Efektler üs parçaları gibi küçültülmüş katmanda çizilir. Oyun durumunu değiştirmez.


const DECK_SHARE := 0.05   # güverte yüksekliği / gemi boyu (çizim ölçeğinde)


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


func update(_game_delta: float) -> void:
	visible = target.visible
	if shown_state >= 2 and is_inside_tree():
		_effects.set_smoke(target.instance_id, get_aim_point() / _effects_scale, shown_state - 1, _effects.fire_scale_for(get_view_size()))


## Gemi kararır; yana yatıp batması konumla birlikte `naval_traffic.gd`'de.
func _wreck() -> void:
	_wrecked = true
	var burnt := Models.material(BURNT, 1.0)
	for mesh: MeshInstance3D in _meshes():
		mesh.material_override = burnt
