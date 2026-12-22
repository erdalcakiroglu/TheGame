extends Node3D
## Gemideki hava savunmasının 3D görüntüsü (KURALLAR §67): kendi modeli yoktur (gemi ya da deniz üssü modelinin
## parçasıdır); yalnızca görüş çizgisi (kırmızı: görüyor, yeşil: menzilde ama arazi gizliyor) ve savunma ateşinin
## çıktığı nokta. Kara savunmasındaki (defense_view.gd) çizgiyle aynı kural. Yalnızca okur.

const ShipModels := preload("res://scripts/view3d/ship_models.gd")
const SEEN := Color(1.0, 0.2, 0.15)
const HIDDEN := Color(0.25, 1.0, 0.45)

var ship_view: Node3D
var target: Node2D            # AirDefense (host'u olan)
var sight_state := "out"      # out | hidden | seen

var _sight: RefCounted        # SightRules
var _aircraft_view: Node3D
var _line: MeshInstance3D
var _line_material := StandardMaterial3D.new()


func setup(defense: Node2D, sight: RefCounted, aircraft_view: Node3D) -> void:
	target = defense
	_sight = sight
	_aircraft_view = aircraft_view
	name = "Onboard_" + defense.instance_id
	_line = MeshInstance3D.new()
	_line.mesh = ImmediateMesh.new()
	_line.top_level = true
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(_line)


func update(_game_delta: float) -> void:
	sight_state = "out"
	var alive: bool = target.visible and not target.is_disabled and not target.is_dormant and _aircraft_view.visible
	var reach: float = _sight.effective_range(target, target.weapon_range) if alive else 0.0
	var aircraft := Vector2(_aircraft_view.position.x, _aircraft_view.position.z)
	if reach > 0.0 and _sight.defense_sees(target.position, reach):
		sight_state = "seen"
	elif reach > 0.0 and target.position.distance_to(aircraft) <= reach:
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


func get_mast_point() -> Vector3:
	if _on_carrier():
		return _carrier_point(ShipModels.CARRIER_MAST)
	if ship_view != null:
		return ship_view.to_global(Vector3(0, 33.5 if target.host.ship_class == "frigate" else 29.5, -10))
	return _sight.mast_point(target.position)


func get_launch_point() -> Vector3:
	if _on_carrier():   # uçağa yakın taraftaki hücre ya da lançer (§170)
		var spots: Array[Vector3] = ShipModels.CARRIER_VLS if is_vertical_launch() else ShipModels.CARRIER_RAM
		var best := _carrier_point(spots[0])
		for spot in spots:
			var at := _carrier_point(spot)
			if at.distance_squared_to(_aircraft_view.position) < best.distance_squared_to(_aircraft_view.position):
				best = at
		return best
	return ship_view.to_global(Vector3(0, 7.1, -36)) if ship_view != null else get_mast_point()


## Dikey fırlatma hücresinden mi çıkar (`ground_targets.json` › `onboard_defense.mount`)?
func is_vertical_launch() -> bool:
	return str(target.get_meta("mount", "")) == "vls"


func _on_carrier() -> bool:
	return ship_view != null and target.host.ship_class == "carrier"


# Model biriminde verilen nokta: geminin ölçeği ve dönüşüyle dünyaya çevrilir.
func _carrier_point(local: Vector3) -> Vector3:
	return (ship_view._model.get_child(0) as Node3D).to_global(local)
