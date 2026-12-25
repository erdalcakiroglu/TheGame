extends Node3D
## Devriye gemilerinin görünümü: gövde, dümen suyu ve radar dönüşü. Konum, yön ve seyir durumu kuraldan
## (`scripts/systems/naval_patrol.gd`) okunur; bu dosya oyun durumunu değiştirmez.
const Models := preload("res://scripts/view3d/models.gd")
const ShipModels := preload("res://scripts/view3d/ship_models.gd")

var patrol: RefCounted   # NavalPatrol
## Hasarlı gemi yana yatar (derece; sağlam, hafif, orta, ağır hasar). `data/view3d.json › effects.ship_list_deg` (§187).
var list_deg: Array = []
var _radars: Array[Node3D] = []
var _wakes: Array[MeshInstance3D] = []


func build(naval_patrol: RefCounted) -> void:
	patrol = naval_patrol


## length: gerçek ölçekli haritada geminin boyu (birim, KURALLAR §123); 0 ise eski haritanın sabit oranı.
func register(view: Node3D, host: Node2D, length := 0.0, wake_length := 1.0) -> Node3D:
	var frigate: bool = host.ship_class == "frigate"
	var carrier: bool = host.ship_class == "carrier"
	view.name = str(host.ship_class).capitalize()
	add_child(view, true)
	if not frigate and length <= 0.0:
		view.scale = Vector3(0.78, 0.78, 0.7)
	var hull := Node3D.new()
	var model := Node3D.new()   # ölçek burada: gövdenin kendi dönüşü ve görünümün yazısı etkilenmez
	hull.add_child(model)
	var radar: Node3D = null
	if carrier:
		radar = ShipModels.build_carrier(model)
	elif host.ship_class == "submarine":
		ShipModels.build_submarine(model)
	else:
		radar = ShipModels.build(model, frigate)
	_radars.append(radar)
	var s := 1.0
	if length > 0.0:
		s = length / ShipModels.LENGTH
		model.scale = Vector3.ONE * s
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://scripts/view3d/ship_wake.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 178)
	if carrier:
		plane.size = Vector2(120, 200)
	plane.size.y *= wake_length   # uzayan dümen suyu kıçtan geriye uzar (§124)
	var wake := Models.part(view, plane, Vector3(0, maxf(0.44 * s, 0.05), (56.0 + plane.size.y * 0.5 * (1.0 - 1.0 / wake_length)) * s), foam)
	wake.scale = Vector3.ONE * s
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
		var s: float = _wakes[i].scale.x
		ship.position = Vector3(at.x, -7.0 * s if sunk else 0.13 * s * sin(phase), at.y)
		var state: int = host.get_state_index()
		var heel := deg_to_rad(float(list_deg[mini(state, list_deg.size() - 1)])) if not list_deg.is_empty() else 0.0
		ship.rotation = Vector3(0.004 * sin(phase * 0.8), -PI / 2 - host.facing.angle(), 0.48 if sunk else heel + 0.015 * cos(phase))
		var wake := _wakes[i]
		wake.visible = host.sailing
		if wake.visible:
			var foam := wake.material_override as ShaderMaterial
			foam.set_shader_parameter("phase", elapsed)
			foam.set_shader_parameter("speed", patrol.throttle(patrol.ships.find(host), elapsed))
		if host.onboard_defense != null and not host.onboard_defense.is_disabled and _radars[i] != null:
			_radars[i].rotation.y = elapsed * TAU / 4.0
