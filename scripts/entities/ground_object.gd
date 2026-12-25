extends Node2D
## Yer nesnesi (depo, komuta tesisi, radar, köprü, havaalanı, gemi, konvoy): can ve hasar durumu tutar.
## İsteğe bağlı devriye (`set_patrol`): iki nokta arasında gidip gelir (gemi, konvoy, devriye savunması; KURALLAR §33, §65).
## Hasar durumu tam can yüzdesinden hesaplanır; eşikler ground_targets.json'dadır.
## Görünümü yoktur; 3D model (view3d/ground_target_view.gd) bu durumu okur.

const SitePlan := preload("res://scripts/view3d/site_plan.gd")

signal hp_changed(hp: int, max_hp: int)
signal state_changed(state_id: String)
signal disabled

var instance_id := ""
var target_id := ""
var display_name := ""
var max_hp := 0
var hp := 0
var state_id := ""
var is_disabled := false

var _states: Array = []
var _state_index := 0
var _shape := ""
var _model := ""     # hava savunmasında araç modeli (gun, manpads, tracked, vls, long_range)
var _size := 0.0
var _soldiers := 0   # çevresindeki asker sayısı (yalnız görüntü, KURALLAR §58)
var _buildings: Array = []   # çevresindeki kışla ve yatakhaneler (yalnız görüntü, KURALLAR §58)
var facing := Vector2.DOWN   # Dağ deposunun kapı yönü veya devriye gemisinin baş yönü.
var ship_class := ""
var parts: Array = []      # tek hedef sayılan üs parçaları (KURALLAR §123); tek parçada boş
var route: Array = []      # kendi devriye rotası olan gemi (§123)
var route_speed := 0.0     # birim/sn
var route_dock := 0.0          # rotanın ilk noktasında bekleme (sn); 0: rıhtıma uğramaz (§137)
var part := ""   # bağlı üs parçası ("<üs>/<liste>/<sıra>", KURALLAR §115); yoksa boş
var sailing := false
var route_port: Array = []    # rotanın başından limandaki yere giden noktalar (§183); boşsa liman rotanın başıdır
var route_offset := Vector2.ZERO   # görev grubundaki yer: rota noktasına göre (sancak, ileri), birim (§197)
var route_return_factor := 0.0     # hasarlıyken limana dönüş hızı çarpanı (§198); 0: genel kural
## Hasarlı geminin durumu (KURALLAR §183): "" devriyede, "return" limana dönüyor, "docked" limanda onarımda,
## "adrift" olduğu yerde hareketsiz. `nav_at`: dönüşte rota üstündeki yer (−1: rota bitti), `nav_port`: liman yolundaki yer.
var nav_mode := ""
var nav_at := 0.0
var nav_port := 0.0
## Korunaklı hedef (dağ deposu, KURALLAR §92): {front_arc_deg, armor, hit_penalty}; korumasızsa boş.
var protection: Dictionary = {}
var onboard_defense: Node2D = null   # gemideki hava savunması (KURALLAR §67); yoksa null
var onboard_defenses: Array = []     # gemideki bütün savunmalar (§170); ilki `onboard_defense`
var patrol_speed := 0.0   # 0 ise sabit
var _patrol_from := Vector2.ZERO
var _patrol_to := Vector2.ZERO
var _patrol_travelled := 0.0


func setup(spawn_id: String, target_data: Dictionary, world_position: Vector2) -> void:
	instance_id = spawn_id
	target_id = str(target_data["id"])
	display_name = str(target_data["display_name"])
	max_hp = int(target_data["max_hp"])
	hp = max_hp
	_states = target_data["visual_states"]
	var visual: Dictionary = target_data["visual"]
	_shape = str(visual["shape"])
	_model = str(visual.get("model", ""))
	_size = float(visual["size"])
	_soldiers = int(visual.get("soldiers", 0))
	_buildings = visual.get("buildings", []).duplicate()
	position = world_position
	protection = target_data.get("protection", {})
	_state_index = _compute_state_index()
	state_id = str(_states[_state_index]["id"])


## 0 sağlam … 4 devre dışı.
func get_state_index() -> int:
	return _state_index


func get_shape() -> String:
	return _shape


func get_model() -> String:
	return _model


func get_visual_size() -> float:
	return _size


func set_visual_size(size: float) -> void:
	_size = size


func get_soldier_count() -> int:
	return _soldiers


func get_buildings() -> Array:
	return _buildings


func get_hp_percent() -> float:
	return 100.0 * float(hp) / float(max_hp)


## Devriye: başlangıç konumu ile `to` arasında `speed` (birim/sn, oyun zamanı) hızıyla gidip gelir.
func set_patrol(to: Vector2, speed: float) -> void:
	_patrol_from = position
	_patrol_to = to
	_patrol_travelled = 0.0
	patrol_speed = speed


## Devre dışı kalınca durur.
func patrol_step(game_delta: float) -> void:
	var length := _patrol_from.distance_to(_patrol_to)
	if patrol_speed <= 0.0 or is_disabled or length <= 0.0:
		return
	_patrol_travelled = fposmod(_patrol_travelled + patrol_speed * game_delta, length * 2.0)
	position = _patrol_from.lerp(_patrol_to, pingpong(_patrol_travelled, length) / length)


func is_moving() -> bool:
	if ship_class != "":
		return sailing and not is_disabled
	return patrol_speed > 0.0 and _patrol_from != _patrol_to


## Gidiş yönü (birim vektör); hareketsiz nesnede sıfır.
func get_heading() -> Vector2:
	if not is_moving():
		return Vector2.ZERO
	if ship_class != "":
		return facing
	var outward := _patrol_travelled < _patrol_from.distance_to(_patrol_to)
	return _patrol_from.direction_to(_patrol_to) if outward else _patrol_to.direction_to(_patrol_from)


func set_facing(degrees: float) -> void:
	facing = SitePlan.facing(degrees)


## Korunaklı hedef yalnız kapısının önündeki yaydan vurulur ve görülür (KURALLAR §92); korumasız hedef her yönden.
func is_exposed_to(point: Vector2) -> bool:
	if protection.is_empty():
		return true
	return absf(facing.angle_to(position.direction_to(point))) <= deg_to_rad(float(protection["front_arc_deg"])) / 2.0


## Zırhtan (kaya, beton) geçen hasar: en az 1.
func absorb(damage: int) -> int:
	if damage <= 0 or protection.is_empty():
		return damage
	return maxi(1, damage - int(protection["armor"]))


## Uçağın görmesi gereken nokta: dağ deposunda kapının önü (arkası kayadır), diğerlerinde hedefin ortası.
func get_sight_point() -> Vector2:
	return position if protection.is_empty() else position + facing * _size * 0.3


## Hasar uygular (komut). Devre dışı nesne hasar almaz.
func apply_damage(amount: int) -> void:
	if amount <= 0 or is_disabled:
		return
	_set_hp(maxi(0, hp - amount))


## Can yeniler. Yalnızca test aracı kullanır; oyun kuralında onarım yoktur.
func repair(amount: int) -> void:
	if amount <= 0:
		return
	_set_hp(mini(max_hp, hp + amount))


func _set_hp(new_hp: int) -> void:
	if new_hp == hp:
		return
	hp = new_hp
	hp_changed.emit(hp, max_hp)
	var was_disabled := is_disabled
	is_disabled = hp <= 0
	var new_index := _compute_state_index()
	if new_index != _state_index:
		_state_index = new_index
		state_id = str(_states[_state_index]["id"])
		state_changed.emit(state_id)
	if is_disabled and not was_disabled:
		disabled.emit()


func _compute_state_index() -> int:
	if hp <= 0:
		return _states.size() - 1
	# Can > 0 iken son durum (devre dışı) seçilemez; eşiğin altındaki en düşük durum "ağır hasarlı"dır.
	var percent := get_hp_percent()
	for i in _states.size() - 1:
		if percent >= float(_states[i]["min_hp_percent"]):
			return i
	return _states.size() - 2


## Görev kaydı (SAVE-01): can, görünürlük ve (hareketli nesnede) konum; görünüm durumu candan türer.
func to_save() -> Dictionary:
	var data := {"hp": hp, "visible": visible, "position": [position.x, position.y], "patrol_travelled": _patrol_travelled}
	if nav_mode != "":
		data["nav"] = [nav_mode, nav_at, nav_port, facing.angle()]
	_save_wreck(data)
	return data


## Batıklar seferin başına dönmez.
func to_world() -> Dictionary:
	var data := {"hp": hp, "visible": visible}
	_save_wreck(data)
	return data


func _save_wreck(data: Dictionary) -> void:
	if ship_class != "" and (is_disabled or nav_mode == "adrift"):   # batık ve hareketsiz gemi yerinde kalır (§183)
		data["wreck_pose"] = [position.x, position.y, facing.angle()]


func from_world(data: Dictionary) -> void:
	_restore_wreck(data)
	_restore_health(int(data.get("hp", max_hp)), bool(data.get("visible", visible)))


func _restore_wreck(data: Dictionary) -> void:
	if ship_class != "" and data.has("wreck_pose"):
		var pose: Array = data.wreck_pose
		position = Vector2(pose[0], pose[1])
		facing = Vector2.from_angle(pose[2])


## Kayıttaki canı yazar. `disabled` sinyali yayılmaz: hedef bu oturumda vurulmadı, ses ve patlama yinelenmez.
func from_save(data: Dictionary) -> void:
	_patrol_travelled = float(data.get("patrol_travelled", 0.0))
	var length := _patrol_from.distance_to(_patrol_to)
	if ship_class == "" and patrol_speed > 0.0 and length > 0.0:
		# Devriye gezen hedef, kaydedilen ilerleme payıyla görevin bugünkü hattına oturur: güzergâh paketle
		# değiştiyse (§194) eski kayıt onu yolun dışında bırakmaz.
		position = _patrol_from.lerp(_patrol_to, pingpong(_patrol_travelled, length) / length)
	elif data.has("position") and get_shape() != "bridge":   # köprü, görev paketindeki yerinde durur
		position = Vector2(float(data["position"][0]), float(data["position"][1]))
	nav_mode = ""
	var nav: Variant = data.get("nav")
	if nav is Array and nav.size() == 4 and str(nav[0]) in ["return", "docked", "adrift"]:
		nav_mode = str(nav[0])
		nav_at = float(nav[1])
		nav_port = float(nav[2])
		facing = Vector2.from_angle(float(nav[3]))
	_restore_wreck(data)
	_restore_health(int(data["hp"]), bool(data["visible"]))


func _restore_health(saved_hp: int, saved_visible: bool) -> void:
	hp = clampi(saved_hp, 0, max_hp)
	is_disabled = hp <= 0
	visible = saved_visible
	_state_index = _compute_state_index()
	state_id = str(_states[_state_index]["id"])
	hp_changed.emit(hp, max_hp)
	state_changed.emit(state_id)
