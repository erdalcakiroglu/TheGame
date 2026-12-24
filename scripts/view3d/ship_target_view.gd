extends "res://scripts/view3d/base_part_view.gd"
## Kendi rotasında dolaşan gemi hedefi (KURALLAR §123): model görünümün çocuğudur, konumu ve batışı
## `naval_traffic.gd` verir. Efektler üs parçaları gibi küçültülmüş katmanda çizilir. Oyun durumunu değiştirmez.


const DECK_SHARE := 0.05   # güverte yüksekliği / gemi boyu (çizim ölçeğinde)
## Hasar durumuna göre yangın noktalarının şiddeti (1 duman, 2 alev, 3 büyük alev): sağlam, hafif, orta, ağır, batık.
const FIRE_LEVELS := [[], [3, 2], [3, 3, 2], [3, 3, 3], [3, 2, 2]]
const GRAZED := [2]          # canı %75'in üstünde ama isabet almış gemi: tek noktada küçük yangın (§189)
const CHAR_REACH := 0.18     # yangın noktasının çevresinde kararan üst yapı (gemi boyunun payı)
const CHAR_LONGEST := 0.45   # bundan uzun parça (tekne, güverte) kararmaz
const CHAR_BLEND := 0.72     # yanık rengine yaklaşma payı

var _shown_nav := ""
var _charred := 0            # kararmış yangın noktası sayısı
var _fire_hp := -1           # son yangını başlatan can değeri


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
	if not is_inside_tree() or _effects.fire.is_empty():
		return
	var levels := fire_levels()
	var points: Array = _effects.fire["ship_fire_points"]
	var size: float = _effects.fire_scale_for(get_view_size(), "ship_fire_share", "ship_fire_max_scale")
	var lasting := float(_effects.fire.get("ship_burn_factor", 1.0))
	var along := Vector3(target.facing.x, 0, target.facing.y) * _span
	for i in points.size():
		var key: String = target.instance_id if i == 0 else "%s#%d" % [target.instance_id, i]
		if i < levels.size():
			_effects.set_smoke(key, (get_aim_point() + along * float(points[i])) / _effects_scale, int(levels[i]), size, lasting)
		elif levels.is_empty():
			_effects.clear_smoke(key)   # onarılıp canı dolan gemi


func _manages_fire() -> bool:
	return true


## Hasara göre yangın noktalarının şiddeti. Sağlam gemide boş; canı %75'in üstünde isabet almış gemide tek nokta.
func fire_levels() -> Array:
	if shown_state >= 1:
		return FIRE_LEVELS[mini(shown_state, FIRE_LEVELS.size() - 1)]
	return GRAZED if shown_hp < int(target.max_hp) else []


## Hasarlı geminin durumu hedef yazısına eklenir: limana dönüyor, limanda onarımda, hareketsiz (§183).
func show_damage(state_index: int, hp: int) -> void:
	var hit := _fire_hp >= 0 and hp < _fire_hp
	super(state_index, hp)
	_fire_hp = hp
	if hit and is_inside_tree():   # yeni isabet sönmüş yangını yeniden başlatır
		for i in 3:
			_effects.reignite(target.instance_id if i == 0 else "%s#%d" % [target.instance_id, i])
	_char(fire_levels().size() if hp > 0 else 0)
	_shown_nav = str(target.nav_mode)
	if hp > 0 and _shown_nav != "":
		label.text += " · " + Texts.t("navy.nav_" + _shown_nav)


## Kalıcı hasar görüntüsü (§189): yangın noktalarının çevresindeki üst yapı (köprü, baca, direk, silahlar) yanık
## renge döner; hasar arttıkça daha çok nokta kararır. Tekne ve güverte gibi uzun parçalar kararmaz. Onarılan gemide
## (nokta sayısı azalınca) parçalar eski malzemesine döner. Vurgu katmanına (`material_overlay`) dokunmaz.
func _char(count: int) -> void:
	if count == _charred or _wrecked or _effects == null or _effects.fire.is_empty():
		return
	_charred = count
	var points: Array = _effects.fire["ship_fire_points"]
	var inverse := global_transform.affine_inverse() if is_inside_tree() else transform.affine_inverse()
	var copies := {}
	for mesh: MeshInstance3D in _meshes():
		if mesh.has_meta("clean"):   # önce eski hâline döner
			mesh.material_override = mesh.get_meta("clean")
			mesh.remove_meta("clean")
		var to_view: Transform3D = inverse * mesh.global_transform if is_inside_tree() else _to_view(mesh)
		var box: AABB = to_view * mesh.get_aabb()
		if box.size.z > _span * CHAR_LONGEST:
			continue
		var burnt := false
		for i in mini(count, points.size()):   # gemi görünümün -Z yönüne bakar
			burnt = burnt or absf(box.get_center().z + _span * float(points[i])) < _span * CHAR_REACH
		var source := mesh.material_override as StandardMaterial3D
		if not burnt or source == null:
			continue
		if not copies.has(source):
			var copy := source.duplicate() as StandardMaterial3D
			copy.albedo_color = source.albedo_color.lerp(BURNT, CHAR_BLEND)
			copies[source] = copy
		mesh.set_meta("clean", source)
		mesh.material_override = copies[source]


## Ağın görünüm eksenindeki dönüşümü (sahne ağacına girmeden önce).
func _to_view(mesh: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var node: Node3D = mesh
	while node != null and node != self:
		result = node.transform * result
		node = node.get_parent() as Node3D
	return result


## Gemi kararır; yana yatıp batması konumla birlikte `naval_traffic.gd`'de.
func _wreck() -> void:
	_wrecked = true
	var burnt := Models.material(BURNT, 1.0)
	for mesh: MeshInstance3D in _meshes():
		mesh.material_override = burnt
