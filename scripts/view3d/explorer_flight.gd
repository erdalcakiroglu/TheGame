extends Node3D
## Keşif, kariyer uçağından ve görev kaydından bağımsız bir uçak kullanır.
const Aircraft := preload("res://scenes/entities/aircraft.tscn")
const AircraftView := preload("res://scripts/view3d/aircraft_view.gd")
const EngineSound := preload("res://scripts/systems/engine_sound.gd")
const GameClock := preload("res://scripts/core/game_clock.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const Texts := preload("res://scripts/core/texts.gd")
const CLEARANCE := 12.0
var plane: Node2D
var body := AircraftView.new()
var clock: GameClock
var altitude := 0.0
var desired := 0.0
var zoom := 54.0
var paused := false
var active := true
var _ceiling := 0.0
var _bounds: Rect2
var unit_m := 10.0   # bir birimin metre karşılığı (KURALLAR §117)
var _ground: Callable
var _camera: Camera3D
var _status: Label
var _dragging := false
var _anchor := Vector2.ZERO
var _stick := Vector2.ZERO
var _runway_start := Vector2.INF   # pistten kalkışta kalkış koşusunun başladığı nokta
var _takeoff_distance := 0.0

## runway: [üs noktası, pist yönü (radyan)] verilirse uçuş pistten kalkışla başlar (KURALLAR §109).
func setup(catalog: RefCounted, bounds: Rect2, ground: Callable, camera: Camera3D, status: Label, runway: Array = []) -> void:
	_ground = ground
	_camera = camera
	_status = status
	_bounds = bounds.grow(-150.0)
	var data: Dictionary = catalog.get_aircraft("uav_tb2")
	var settings := ViewSettings.read()
	_ceiling = float(data.altitude.ceiling_m)/unit_m
	_takeoff_distance = float(data.flight.takeoff_distance)
	clock = GameClock.new(catalog.settings.time_modes,catalog.settings.time_settings)
	plane = Aircraft.instantiate()
	add_child(plane)
	plane.visible = false
	plane.setup(data,Vector2.ZERO,bounds.size)
	add_child(body)
	body.motion = settings.aircraft_motion
	body.setup(plane,plane.aircraft_id,plane.display_name,1.5)
	var engine := EngineSound.new()
	add_child(engine)
	engine.setup(plane,clock,catalog.get_engine(data.engine_sound),catalog.settings.audio_settings,data.game_stats.move_speed)
	if runway.is_empty():
		deploy(Vector2(-8600,1030),0.1,115.0)
	else:
		take_off(runway[0],runway[1])

## Pistte, yerde başlar: kalkış koşusu boyunca düz gider ve görevdeki gibi kalkış uzaklığında havalanır.
func take_off(at: Vector2, heading: float) -> void:
	plane.start_free_flight(_bounds,at,heading)
	_runway_start = at
	altitude = _ground.call(at)
	desired = minf(_ceiling,altitude+115.0)
	paused = false
	set_active(true)

func deploy(at: Vector2, heading: float, height: float) -> void:
	plane.start_free_flight(_bounds,at,heading)
	_runway_start = Vector2.INF
	altitude = minf(_ceiling,_ground.call(at)+height)
	desired = altitude
	paused = false
	set_active(true)

func set_active(on: bool) -> void:
	active = on
	visible = on
	_dragging = false
	_stick = Vector2.ZERO
	clock.set_speed(1.0 if active and not paused else 0.0)
	if active:
		_present(0.0)

func advance(delta: float) -> void:
	if not active or paused:
		return
	var turn := Input.get_axis("ui_left","ui_right") + float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
	var climb := Input.get_axis("ui_down","ui_up") + float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))
	var dt := minf(delta,0.1)*(3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	step(dt,turn+_stick.x,climb+_stick.y)

func is_rolling() -> bool:
	return _runway_start != Vector2.INF

func step(dt: float, turn: float, climb: float) -> void:
	if is_rolling():
		# Kalkış koşusu: dümen kapalı; yerden yükseklik kalkış uzaklığı boyunca 0'dan seyir payına çıkar.
		plane.fly_free(0.0,dt)
		var run: float = plane.position.distance_to(_runway_start)
		if run < _takeoff_distance:
			var lift := run/_takeoff_distance
			altitude = float(_ground.call(plane.position))+CLEARANCE*lift*lift
			_present(dt)
			return
		_runway_start = Vector2.INF
	plane.fly_free(turn,dt)
	desired = clampf(desired+clampf(climb,-1,1)*dt*29.0,CLEARANCE,_ceiling)
	# Önümüzdeki yükseltileri örnekleyerek sırtlardan önce tırman.
	var floor_height := float(_ground.call(plane.position))+CLEARANCE
	var target := maxf(floor_height,desired)
	for i in range(1,13):
		var ahead: Vector2 = plane.position+plane.get_forward()*i*9.0
		target = maxf(target,_ground.call(ahead)+CLEARANCE-i*2.0)
	altitude = maxf(floor_height,move_toward(altitude,target,dt*(48.0 if target > altitude else 23.0)))
	_present(dt)

func _present(dt: float) -> void:
	body.update(altitude,dt)
	var dir: Vector2 = plane.get_forward()
	var forward := Vector3(dir.x,0,dir.y)
	var eye := body.position-forward*zoom+Vector3.UP*zoom*0.34
	for i in range(1,9):
		var t := i/8.0
		var ground: float = _ground.call(plane.position-dir*zoom*t)
		eye.y = maxf(eye.y, altitude+(ground+3.0-altitude)/t)
	_camera.near = 0.3
	_camera.look_at_from_position(eye,body.position+forward*zoom*0.58)
	var agl := altitude-float(_ground.call(plane.position))
	var heading := posmod(roundi(rad_to_deg(plane.rotation)),360)
	_status.text = Texts.t("explore.flight",[plane.display_name,heading,altitude*unit_m,agl*unit_m])
	if paused:
		_status.text += "    ·    "+Texts.t("explore.paused")
	_status.text += "\n"+Texts.t("explore.keys")

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		paused = not paused
		set_active(true)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_anchor = event.position
			_stick = Vector2.ZERO
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom*(0.85 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.18),28,155)
			_present(0.0)
	elif event is InputEventMouseMotion and _dragging:
		_stick = ((event.position-_anchor)*Vector2(1,-1)/110).limit_length()

