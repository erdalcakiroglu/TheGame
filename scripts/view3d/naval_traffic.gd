extends Node3D
## Devriye gemilerinin görünümü: gövde, dümen suyu ve radar dönüşü. Konum, yön ve seyir durumu kuraldan
## (`scripts/systems/naval_patrol.gd`) okunur; bu dosya oyun durumunu değiştirmez.
const Models := preload("res://scripts/view3d/models.gd")
const ShipModels := preload("res://scripts/view3d/ship_models.gd")

var patrol: RefCounted   # NavalPatrol
var _radars: Array[Node3D] = []
var _wakes: Array[MeshInstance3D] = []


func build(naval_patrol: RefCounted) -> void:
	patrol = naval_patrol


func register(view: Node3D, host: Node2D) -> Node3D:
	var frigate: bool = host.ship_class == "frigate"
	view.name = "Frigate" if frigate else "Corvette"
	add_child(view)
	if not frigate:
		view.scale = Vector3(0.78, 0.78, 0.7)
	var hull := Node3D.new()
	_radars.append(ShipModels.build(hull, frigate))
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://scripts/view3d/ship_wake.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 178)
	var wake := Models.part(view, plane, Vector3(0, 0.44, 56), foam)
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wakes.append(wake)
	return hull


func update(elapsed: float) -> void:
	for i in get_child_count():
		var ship: Node3D = get_child(i)
		var host: Node2D = ship.target
		var at: Vector2 = host.position
		var phase := elapsed * 0.95 + i
		var sunk: bool = host.is_disabled
		ship.position = Vector3(at.x, -7.0 if sunk else 0.13 * sin(phase), at.y)
		ship.rotation = Vector3(0.004 * sin(phase * 0.8), -PI / 2 - host.facing.angle(), 0.48 if sunk else 0.015 * cos(phase))
		var wake := _wakes[i]
		wake.visible = host.sailing
		if wake.visible:
			var foam := wake.material_override as ShaderMaterial
			foam.set_shader_parameter("phase", elapsed)
			foam.set_shader_parameter("speed", patrol.throttle(patrol.ships.find(host), elapsed))
		if not host.onboard_defense.is_disabled:
			_radars[i].rotation.y = elapsed * TAU / 4.0
