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
		_effects.set_smoke(target.instance_id, global_position + Vector3(0, 8, 0), shown_state - 1)
	_update_sight()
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
	var caps: Array = pack.get_meta("caps", [])
	if not caps.is_empty():   # kapaklı kanister (S-300): sıradaki kanisterin kapağı fırlar, füze onun ağzından çıkar
		var fired := int(pack.get_meta("fired", 0))
		pack.set_meta("fired", fired + 1)
		var cap: Array = caps[fired % caps.size()]
		(cap[0] as Node3D).visible = false
		return pack.to_global(cap[1])
	return pack.to_global(pack.get_meta("muzzle"))


## Füze dik mi çıkar (dik kanisterli fırlatıcı): yol yay çizer, çıkış dumanı yukarı gider.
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
