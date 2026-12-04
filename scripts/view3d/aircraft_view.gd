extends Node3D
## Uçağın 3D görüntüsü: model, konum, yön, yatış, yunuslama, pervane, iniş takımı, jet alevi.
## Durumu yalnızca okur.

const AircraftModels := preload("res://scripts/view3d/aircraft/catalog.gd")

var rest := 3.0   # yerdeyken gövde merkezinin zeminden yüksekliği

var _aircraft: Node2D
var _propellers: Array[Node] = []
var _gear: Node3D
var _exhaust: Node3D   # yalnızca jetlerde
var _last_rotation := 0.0
var _last_altitude := 0.0
var _bank := 0.0
var _pitch := 0.0


func setup(aircraft: Node2D, type_id: String, title: String, scale_factor: float) -> void:
	_aircraft = aircraft
	var body: Node3D = AircraftModels.build(type_id, title)
	body.name = "Body"
	body.scale = Vector3.ONE * scale_factor
	add_child(body)
	_propellers = body.find_children("Propeller*", "Node3D", false, false)
	_gear = body.get_node("Gear")
	_exhaust = body.get_node_or_null("Exhaust")
	rest = float(body.get_meta("ground_height")) * scale_factor + 0.5
	_last_rotation = aircraft.rotation


## game_delta: geçen oyun süresi (duraklatmada 0: görüntü donar).
func update(altitude: float, game_delta: float) -> void:
	if game_delta > 0.0:
		var airborne: bool = _aircraft.is_airborne()
		var turn := wrapf(_aircraft.rotation - _last_rotation, -PI, PI) / game_delta
		var climb := (altitude - _last_altitude) / game_delta
		var blend := minf(1.0, game_delta * 4.0)
		_bank = lerpf(_bank, clampf(-turn * 1.6, -0.6, 0.6) if airborne else 0.0, blend)
		_pitch = lerpf(_pitch, clampf(climb * 0.004, -0.2, 0.2) if airborne else 0.0, blend)
		for propeller in _propellers:
			if airborne:
				propeller.rotate_z(minf(game_delta, 0.1) * 38.0)
	_last_rotation = _aircraft.rotation
	_last_altitude = altitude
	position = Vector3(_aircraft.position.x, altitude, _aircraft.position.y)
	rotation = Vector3(_pitch, -_aircraft.rotation, _bank)
	_gear.visible = _aircraft.get_visual_lift() < 0.6
	for propeller in _propellers:
		propeller.get_node("Blur").visible = _aircraft.is_airborne()
	if _exhaust != null:
		_exhaust.visible = _aircraft.is_airborne()
