extends "res://scripts/view3d/ground_target_view.gd"
## Hava savunmasının 3D görüntüsü: araç, devriye hareketi, fırlatıcının araca dönmesi, durum yazısı ve
## görüş çizgisi (kırmızı: görüyor, yeşil: menzilde ama arazi gizliyor). Yalnızca okur.

const SEEN := Color(1.0, 0.2, 0.15)
const HIDDEN := Color(0.25, 1.0, 0.45)

var sight_state := "out"     # out | hidden | seen

var _terrain: RefCounted
var _sight: RefCounted       # SightRules
var _aircraft_view: Node3D
var _line: MeshInstance3D
var _line_material := StandardMaterial3D.new()
var _turret: Node3D
var _state_index_text := ""


func setup_defense(terrain: RefCounted, sight: RefCounted, aircraft_view: Node3D) -> void:
	_terrain = terrain
	_sight = sight
	_aircraft_view = aircraft_view
	_turret = get_child(0).get_node_or_null("Turret")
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
	if shown_state >= 2:
		_effects.set_smoke(target.instance_id, global_position + Vector3(0, 8, 0), shown_state - 1)
	_update_sight()
	_update_label()


func get_mast_point() -> Vector3:
	return _sight.mast_point(target.position)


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
	if _turret != null and sight_state == "seen" and not TargetModels.is_fallen(_turret, shown_state):
		var to := _aircraft_view.position - global_position
		_turret.rotation.y = atan2(-to.x, -to.z)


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
