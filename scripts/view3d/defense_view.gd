extends "res://scripts/view3d/ground_target_view.gd"
## Hava savunmasının 3D görüntüsü: araç, devriye hareketi (araç gidiş yönüne döner), kule, namlu ve takip radarının
## araca dönmesi, durum yazısı ve görüş çizgisi (kırmızı: görüyor, yeşil: menzilde ama arazi gizliyor). Yalnızca okur.

const SEEN := Color(1.0, 0.2, 0.15)
const HIDDEN := Color(0.25, 1.0, 0.45)
const HULL_TURN_RATE := 0.7   # rad/sn: devriyenin ucunda araç yerinde döner (yalnız görüntü)

var sight_state := "out"     # out | hidden | seen

var _terrain: RefCounted
var _sight: RefCounted       # SightRules
var _aircraft_view: Node3D
var _line: MeshInstance3D
var _line_material := StandardMaterial3D.new()
var _state_index_text := ""
var _heading_known := false   # ilk karede araç doğrudan gidiş yönüne konur
var _salvo := 0                # sıradaki fırlatıcıyı seçer (yalnız görüntü)
var _deploy_known := false    # ilk karede açılan parçalar doğrudan yerine konur
var canister: Dictionary = {}  # view3d.json › canister: kapak fırlaması ve yeniden dolum süreleri
var _packs := {}               # kapaklı fırlatıcı → {fired: atılan kanister, reload: kalan süre ya da -1}
var _lids: Array = []          # havadaki kapaklar: {node, rest, age, velocity, pivot, offset}


func setup_defense(terrain: RefCounted, sight: RefCounted, aircraft_view: Node3D) -> void:
	_terrain = terrain
	_sight = sight
	_aircraft_view = aircraft_view
	_line = MeshInstance3D.new()
	_line.mesh = ImmediateMesh.new()
	_line.top_level = true     # uçları dünya koordinatında verilir
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(_line)


func update(game_delta: float) -> void:
	super(game_delta)
	var at: Vector2 = target.position
	position = Vector3(at.x, _terrain.get_surface(at), at.y)
	var heading: Vector2 = target.get_heading()
	if heading != Vector2.ZERO and shown_state < 4:   # araçların önü −z yönündedir
		var goal := atan2(-heading.x, -heading.y)
		var limit := HULL_TURN_RATE * minf(game_delta, 0.1) if _heading_known else TAU
		_model.rotation.y += clampf(wrapf(goal - _model.rotation.y, -PI, PI), -limit, limit)
		_heading_known = true
	if shown_state >= 2:
		UnitDamage.burn(_effects, target, shown_hp, shown_state, get_fire_point(), get_view_size())   # yangın araçla birlikte gider
	_update_sight()
	_update_canisters(game_delta)
	_aim(game_delta)
	_deploy(game_delta)
	_update_label()


func get_mast_point() -> Vector3:
	return _sight.mast_point(target.position)


## Füzenin çıktığı yer: modelde ağzı işaretli fırlatıcı varsa ayakta kalanlar sırayla atar; yoksa direk noktası.
func get_launch_point() -> Vector3:
	var mouths: Array = []
	for node in _model.find_children("*", "Node3D", true, false):
		if node.has_meta("muzzle") and not TargetModels.is_fallen(node, shown_state):
			mouths.append(node)
	if mouths.is_empty():
		return get_mast_point()
	_salvo += 1
	var pack: Node3D = mouths[_salvo % mouths.size()]
	for step in mouths.size():   # dolu kanisteri kalan fırlatıcı öne geçer
		var candidate: Node3D = mouths[(_salvo + step) % mouths.size()]
		var loaded: Array = candidate.get_meta("caps", [])
		if loaded.is_empty() or int(_packs.get(candidate, {}).get("fired", 0)) < loaded.size():
			pack = candidate
			break
	var caps: Array = pack.get_meta("caps", [])
	if caps.is_empty():
		return TargetModels.mouth_point(pack)
	# Kapaklı kanister (S-300, §158): sıradaki kanisterin kapağı fırlar, füze o kanisterin ağzından çıkar. Dört kanister
	# boşalınca araç yeniden doldurulur (yalnız görüntü; atış kuralı bundan etkilenmez).
	var state: Dictionary = _packs.get(pack, {"fired": 0, "reload": -1.0})
	var cap: Array = caps[int(state["fired"]) % caps.size()]
	if int(state["fired"]) < caps.size():
		var lid: Node3D = cap[0]
		_lids.append({"node": lid, "rest": lid.transform, "age": 0.0, "pivot": cap[1], "offset": Vector3.ZERO,
			"velocity": Vector3(0.35 if cap[1].x > 0.0 else -0.35, 1.0, 0.25).normalized() * float(canister.get("lid_speed", 9.0))})
	state["fired"] = int(state["fired"]) + 1
	if int(state["fired"]) >= caps.size() and float(state["reload"]) < 0.0:
		state["reload"] = float(canister.get("reload_seconds", 45.0))
	_packs[pack] = state
	return pack.to_global(cap[1])


## Fırlayan kapaklar ve yeniden dolan kanisterler (yalnız görüntü). Oyun zamanıyla ilerler.
func _update_canisters(game_delta: float) -> void:
	var gravity := float(canister.get("lid_gravity", 9.8))
	var life := float(canister.get("lid_seconds", 1.4))
	for lid in _lids:
		var node: Node3D = lid["node"]
		lid["age"] += game_delta
		lid["velocity"] += Vector3.DOWN * gravity * game_delta
		lid["offset"] += lid["velocity"] * game_delta
		# Kapak kendi merkezi çevresinde takla atar (düğümün başı menteşededir, kapak ondan uzaktadır).
		var pivot: Vector3 = lid["pivot"]
		node.transform = (lid["rest"] as Transform3D) * Transform3D(Basis(), lid["offset"] + pivot) \
			* Transform3D(Basis(Vector3.RIGHT, 6.0 * float(lid["age"])), Vector3.ZERO) * Transform3D(Basis(), -pivot)
		if lid["age"] >= life:   # yere düşen kapak kaybolur; düğüm yeniden dolum için yerine döner
			node.visible = false
			node.transform = lid["rest"]
	_lids = _lids.filter(func(lid): return lid["age"] < life)
	for pack in _packs:
		var state: Dictionary = _packs[pack]
		if float(state["reload"]) < 0.0:
			continue
		state["reload"] = float(state["reload"]) - game_delta
		if float(state["reload"]) <= 0.0:
			state["reload"] = -1.0
			state["fired"] = 0
			for cap in pack.get_meta("caps", []):
				if not _lids.any(func(lid): return lid["node"] == cap[0]):
					(cap[0] as Node3D).visible = true


## Füze dik mi çıkar (dik kanisterli fırlatıcı): yol yay çizer, çıkış dumanı yukarı gider.
## Füze çıkarken ağızda parlama ve duman olur mu (kanisterli ve tüplü fırlatıcılar; top değil).
func has_launch_blast() -> bool:
	return bool(_model.get_meta("launch_blast", false))


func is_vertical_launch() -> bool:
	return bool(_model.get_meta("vertical_launch", false))


## Uçan füzenin biçimi (modelin bildirdiği); boşsa ortak füze çizilir.
func get_missile_shape() -> String:
	return str(_model.get_meta("missile", ""))


func _update_sight() -> void:
	sight_state = "out"
	var alive: bool = visible and not target.is_disabled and not target.is_dormant and _aircraft_view.visible
	var reach: float = _sight.effective_range(target, target.weapon_range) if alive else 0.0
	if reach > 0.0 and _sight.defense_sees(target.position, reach):
		sight_state = "seen"
	elif reach > 0.0 and target.position.distance_to(_sight_aircraft()) <= reach:
		sight_state = "hidden"
	_line.visible = sight_state != "out"
	var strip := _line.mesh as ImmediateMesh
	strip.clear_surfaces()
	if not _line.visible:
		return
	_line_material.albedo_color = SEEN if sight_state == "seen" else HIDDEN
	strip.surface_begin(Mesh.PRIMITIVE_LINES, _line_material)
	strip.surface_add_vertex(get_mast_point())
	strip.surface_add_vertex(_aircraft_view.position)
	strip.surface_end()


## Açılan parçalar (HİSAR O+ bloğu, direği, ayakları): kapalıyken ve yürürken toplu, çalışırken açık.
func _deploy(game_delta: float) -> void:
	var deployed: bool = not target.is_dormant and not target.is_moving()
	TargetModels.deploy(_model, deployed, shown_state, minf(game_delta, 0.1), not _deploy_known)
	_deploy_known = true


## Kule, namlu ve takip radarı yalnız uçağı görürken ona döner; görmeyince namlu bekleme açısına iner.
func _aim(game_delta: float) -> void:
	if game_delta <= 0.0:
		return
	var point := _model.global_transform.affine_inverse() * _aircraft_view.position
	TargetModels.aim(_model, point, shown_state, minf(game_delta, 0.1), sight_state == "seen")


func _sight_aircraft() -> Vector2:
	return Vector2(_aircraft_view.position.x, _aircraft_view.position.z)


## Ad ve canın altında durum: kapalı, kilitleniyor, yeniden dolum, hazır.
func _update_label() -> void:
	if shown_hp <= 0:
		return
	var status: String
	if target.is_dormant:
		status = Texts.t("defense.dormant")
	elif target.is_locking():
		status = Texts.t("defense.locking", [ceili(target.lock_left)])
	elif target.cooldown > 0.0:
		status = Texts.t("defense.reload", [ceili(target.cooldown)])
	else:
		status = Texts.t("defense.ready")
	if shown_hp < target.max_hp:   # vurulan parça (KURALLAR §55)
		if target.sensor_damage > 0:
			status += " · " + Texts.t("defense.part_sensor_" + target.sensor)
		if target.launcher_damage > 0:
			status += " · " + Texts.t("defense.part_launcher")
	label.text ="%s %d/%d\n%s" % [target.display_name, shown_hp, target.max_hp, status]
	label.modulate = Color(1.0, 0.5, 0.42) if target.is_locking() else Color(1.0, 0.88, 0.68)
