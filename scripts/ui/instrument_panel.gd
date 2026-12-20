extends PanelContainer
## Sol üstteki kokpit benzeri gösterge paneli: durum, hız, yükseklik, yön, üs mesafesi, enerji, can, hava ve rüzgar.
## Pusula, yapay ufuk, enerji ve tehdit uyarıları da buradadır. Yalnızca okur (KURALLAR §23).
## Yükseklik AltitudeSystem'den okunur; rüzgarın hıza etkisi aracın kendisinde uygulanır.

const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const FlightGauges := preload("res://scripts/ui/flight_gauges.gd")

## Araç etkin bir savunmanın menziline girdiğinde bir kez yayılır (ses için).
signal threat_started

const FONT_SIZE := 12      # panel görüşü kapatmasın diye küçük
const PANEL_WIDTH := 206.0   # "KİLİTLENİYOR N" lambası da sığar; panel genişliği zıplamaz
const LAMP_OFF := 0.3      # sönük lamba yine de okunur
const BLINK_MS := 400
const MAX_BANK := 30.0    # yapay ufukta en çok yatış (derece)
const BANK_RATE := 90.0   # yatışın değişme hızı (derece/oyun sn)

var altitude := 0.0   # gösterilen yükseklik (m); yerde 0
var energy_warning := false
var threat_warning := false
var lock_warning := false   # en az bir savunma kilitleniyor
var lock_seconds := 0       # kilitlenmede ilk ateşe kalan süre (sn, yukarı yuvarlanmış); yoksa 0
var speed_kmh := 0.0        # gösterilen hız (yeni HUD sayısal okur)
var heading_deg := 0        # gösterilen yön (0 = kuzey, saat yönünde)
var gauges: Control
var sight: RefCounted = null             # tehdit: savunma gerçekten görüyorsa (boşsa yalnız menzil)
var altitude_system: RefCounted = null

var _defenses: Array = []
var _energy_lamp: Label
var _threat_lamp: Label
var _last_heading := 0.0
var _pitch := 0.0

var _aircraft: Node2D
var _clock: RefCounted
var _display: Dictionary
var _last_elapsed := 0.0
var _values := {}     # satır adı -> Label
var _energy_bar: ProgressBar
var _hp_bar: ProgressBar


func setup(aircraft: Node2D, clock: RefCounted, display: Dictionary, weather: Dictionary, defenses: Array) -> void:
	_defenses = defenses
	_aircraft = aircraft
	_clock = clock
	_display = display
	position = Vector2(8, 8)
	custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	add_child(column)
	var lamps := HBoxContainer.new()
	lamps.add_theme_constant_override("separation", 8)
	column.add_child(lamps)
	_energy_lamp = _add_lamp(lamps, "panel.warn_energy", Color(1.0, 0.75, 0.2))
	_threat_lamp = _add_lamp(lamps, "panel.warn_threat", Color(1.0, 0.3, 0.25))
	gauges = FlightGauges.new()
	gauges.wind_from = float(weather["wind"]["direction_deg"])
	column.add_child(gauges)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", -2)
	column.add_child(grid)
	for key in ["state", "speed", "altitude", "heading", "base", "endurance", "weather", "wind"]:
		var name_label := Label.new()
		name_label.text = Texts.t("panel." + key)
		name_label.add_theme_font_size_override("font_size", FONT_SIZE)
		name_label.add_theme_color_override("font_color", Color(0.65, 0.75, 0.8))
		grid.add_child(name_label)
		var value := Label.new()
		value.add_theme_font_size_override("font_size", FONT_SIZE)
		grid.add_child(value)
		_values[key] = value
		# Hava durumu sağ üst panelde yazar; burada yinelenmez.
		name_label.visible = key != "weather" and not (key == "base" and _aircraft.free_flight)
		value.visible = key != "weather" and not (key == "base" and _aircraft.free_flight)
	_energy_bar = _add_bar(column, "panel.energy")
	_hp_bar = _add_bar(column, "panel.hp")
	_values["weather"].text = str(weather["display_name"])
	var wind: Dictionary = weather["wind"]
	_values["wind"].text = Texts.t("panel.wind_value",
		[int(wind["speed"]), wind_name(float(wind["direction_deg"])), int(wind["direction_deg"])])
	refresh()


func _add_lamp(parent: Control, text_key: String, color: Color) -> Label:
	var lamp := Label.new()
	lamp.text = Texts.t(text_key)
	lamp.add_theme_font_size_override("font_size", FONT_SIZE)
	lamp.add_theme_color_override("font_color", color)
	lamp.modulate.a = LAMP_OFF
	parent.add_child(lamp)
	return lamp


func _add_bar(parent: Control, label_key: String) -> ProgressBar:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = Texts.t(label_key)
	label.custom_minimum_size = Vector2(46, 0)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_font_size_override("font_size", 10)
	row.add_child(bar)
	return bar


## Pusula yönü adı (0° = kuzey, saat yönünde).
static func wind_name(degrees: float) -> String:
	return Texts.compass(degrees)


## Başka bir uçağa geçildi: ölçek ve uyarı eşiği değişir.
func set_display(display: Dictionary) -> void:
	_display = display
	altitude = 0.0
	refresh()


func get_value_text(key: String) -> String:
	return _values[key].text


func _process(_delta: float) -> void:
	if _aircraft != null:
		refresh()


## 13700 -> "13.700"
static func group_digits(value: int) -> String:
	var text := str(value)
	var at := text.length() - 3
	while at > 0:
		text = text.insert(at, ".")
		at -= 3
	return text


## Göstergeleri günceller (duraklatmada sabit kalır).
func refresh() -> void:
	var game_delta := maxf(0.0, _clock.elapsed - _last_elapsed)
	_last_elapsed = _clock.elapsed
	var flying: bool = not _aircraft.is_disabled and _aircraft.is_airborne()
	var before := altitude
	altitude = altitude_system.get_meters() if flying and altitude_system != null else 0.0
	if game_delta > 0.0:
		_pitch = signf(altitude - before) * 0.6 if flying and absf(altitude - before) > 0.05 else 0.0
	var speed: float = _aircraft.get_current_speed() * float(_display["speed_scale"])
	speed_kmh = speed
	_values["state"].text = Texts.t("panel.state_" + _state_key())
	_values["speed"].text = Texts.t("panel.speed_value", [int(round(speed))])
	var level: String = altitude_system.level_name() if altitude_system != null else "-"
	_values["altitude"].text = Texts.t("panel.altitude_level", [group_digits(int(round(altitude / 10.0)) * 10), level])
	var heading := int(round(fposmod(rad_to_deg(_aircraft.rotation), 360.0))) % 360
	heading_deg = heading
	_values["heading"].text = Texts.t("panel.heading_value", [heading, wind_name(heading)])
	_values["base"].text = UiFormat.distance(_aircraft.position.distance_to(_aircraft.get_base_position()))
	_values["endurance"].text = Texts.t("panel.endurance_value", [int(_aircraft.get_endurance_seconds()) / 60, int(_aircraft.get_endurance_seconds()) % 60])
	_energy_bar.max_value = _aircraft.max_energy
	_energy_bar.value = _aircraft.energy
	_hp_bar.max_value = _aircraft.max_hp
	_hp_bar.value = _aircraft.hp
	_refresh_gauges(heading, game_delta)
	_refresh_warnings()


func _refresh_gauges(heading: float, game_delta: float) -> void:
	gauges.heading = heading
	var to_base: Vector2 = _aircraft.get_base_position() - _aircraft.position
	gauges.home_bearing = fposmod(rad_to_deg(to_base.angle()) + 90.0, 360.0)
	gauges.pitch = _pitch
	# Yatış dönüş hızıyla orantılıdır; sağa dönerken ufuk sola yatar. Duraklatmada sabit kalır.
	var turn := wrapf(rad_to_deg(_aircraft.rotation) - _last_heading, -180.0, 180.0)
	if game_delta > 0.0:
		_last_heading = rad_to_deg(_aircraft.rotation)
		var bank := clampf(-turn / game_delta, -MAX_BANK, MAX_BANK) if _aircraft.is_airborne() else 0.0
		gauges.roll = move_toward(gauges.roll, bank, BANK_RATE * game_delta)
	gauges.queue_redraw()


## Kilitlenme sürerken tehdit lambası "KİLİTLENİYOR N" (kalan saniye) yazar.
## Enerji uyarısı: havada ve enerji eşiğin altında. Tehdit: etkin bir savunmanın menzilinde
## (savunma sis altında olsa da uyarır; yerini göstermez).
func _refresh_warnings() -> void:
	var alive: bool = not _aircraft.is_disabled
	energy_warning = alive and _aircraft.is_airborne() and _aircraft.energy < float(_display["energy_warning"])
	var threatened := false
	var locking := false
	var lock_left := INF   # ilk ateş edebilecek savunmaya kalan süre
	for defense in _defenses:
		if alive and defense.is_locking():
			locking = true
			lock_left = minf(lock_left, defense.lock_left)
		if alive and not defense.is_disabled and not defense.is_dormant and _threatens(defense):
			threatened = true
	if threatened and not threat_warning:
		threat_started.emit()
	threat_warning = threatened
	lock_warning = locking
	lock_seconds = ceili(lock_left) if locking else 0
	_threat_lamp.text = Texts.t("panel.warn_lock", [ceili(lock_left)]) if locking else Texts.t("panel.warn_threat")
	var bright := (Time.get_ticks_msec() / BLINK_MS) % 2 == 0
	_energy_lamp.modulate.a = (1.0 if bright else 0.45) if energy_warning else LAMP_OFF
	_threat_lamp.modulate.a = (1.0 if bright else 0.45) if threat_warning else LAMP_OFF


func _state_key() -> String:
	# Kalkış koşusu ve son yaklaşma/pistte yavaşlama "seyir" değildir (KURALLAR §66).
	if not _aircraft.is_disabled and _aircraft.state != _aircraft.State.SERVICING:
		match _aircraft.phase:
			_aircraft.Phase.TAKEOFF:
				return "takeoff"
			_aircraft.Phase.FINAL, _aircraft.Phase.ROLLOUT, _aircraft.Phase.DESCENT:
				return "landing"
	match _aircraft.state:
		_aircraft.State.MOVING:
			return "moving"
		_aircraft.State.RETURNING:
			return "returning"
		_aircraft.State.SERVICING:
			if _aircraft.get_hangar_progress() >= 0.0:
				return "hangar"
			return "recovery" if _aircraft.is_collecting() else "servicing"
		_aircraft.State.DISABLED:
			return "disabled"
	return "ready" if _aircraft.is_docked() else "loiter"


func _threatens(defense: Node2D) -> bool:
	if sight != null:
		return sight.engages(defense, defense.weapon_range)
	return _aircraft.position.distance_to(defense.position) <= defense.weapon_range
