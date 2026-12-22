extends CanvasLayer
## Görev ekranı arayüzü: alt panelde araç kartı ve mühimmat düğmeleri, üstte olay mesajı.
## Oyun durumunu doğrudan değiştirmez: mühimmat seçimi için aracın komut metodunu çağırır,
## olayları sinyallerden dinler.

const InstrumentPanel := preload("res://scripts/ui/instrument_panel.gd")
const TargetInfoPanel := preload("res://scripts/ui/target_info_panel.gd")
const ControlsHelp := preload("res://scripts/ui/controls_help.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const HangarPanel := preload("res://scripts/ui/hangar_panel.gd")

const MESSAGE_FONT_SIZE := 20
const MESSAGE_MAX_WIDTH := 760.0   # sol gösterge paneli ile sağ üst panelin arası

var _aircraft: Node2D
var _catalog: RefCounted
var _message_seconds := 0.0
var _card_label: Label
var _message_label: Label
var _message_panel: PanelContainer
var _button_row: HBoxContainer
var _buttons := {}   # mühimmat_id -> Button
var _group := ButtonGroup.new()
var _message_token := 0
var _air_defenses: Array = []   # vurulan savunmanın parça mesajı için (yalnızca okunur)
var _clock: RefCounted
var _time_label: Label
var _speed_buttons := {}   # çarpan (float) -> Button
var _speed_group := ButtonGroup.new()
var _controller: RefCounted
var _objectives_label: Label
var volume_control: Control
var _mission_label: Label
var instrument_panel: PanelContainer
var target_info: PanelContainer
var controls_help: PanelContainer
var _time_column: VBoxContainer
var _speed_row: HBoxContainer
var _objectives_announced := false
var abandon_dialog: ConfirmationDialog
var abandon_button: Button
var _speed_before_dialog := 1.0
var hangar_button: Button
var _flew := false   # son pencereden beri havalandı mı
var hangar_panel: PanelContainer

## Oyuncu "Görevi Bırak"ı onayladı. Kararı görev sahnesi verir; HUD oyun durumunu değiştirmez.
signal abandon_requested
signal munition_picked(munition_id: String)   # oyuncu mühimmatı elle seçti (otomatik seçim o hedefte susar, §169)
signal save_exit_requested   # Esc menüsü: görevi askıya al ve çık (SAVE-02)
## Hangar penceresinde seçilen uçak ve yükleme.
signal hangar_requested(uid: String, loadout: Dictionary)


func setup(aircraft: Node2D, combat: RefCounted, catalog: RefCounted, ui_settings: Dictionary,
		defense_system: RefCounted, clock: RefCounted, weather_name: String, controller: RefCounted) -> void:
	_aircraft = aircraft
	_catalog = catalog
	_clock = clock
	_controller = controller
	_message_seconds = float(ui_settings["message_seconds"])
	layer = 10
	_build_message_label()
	_build_bottom_panel()
	_build_time_panel(weather_name)
	clock.speed_changed.connect(func(_m): _refresh_speed_buttons())
	_refresh_speed_buttons()
	combat.attack_resolved.connect(_on_attack_resolved)
	combat.attack_launched.connect(func(result: Dictionary):
		if float(result["flight_seconds"]) > 0.0:
			_show_message(Texts.t("attack.launched", [result["target_name"], ceili(result["flight_seconds"])])))
	defense_system.defense_fired.connect(_on_defense_fired)
	aircraft.hp_changed.connect(func(_hp, _max): _refresh_card())
	aircraft.energy_changed.connect(func(_e, _max): _refresh_card())
	aircraft.returning_started.connect(func(): _show_message(Texts.t("aircraft.returning")))
	aircraft.move_blocked.connect(func(reason: String): _show_message(Texts.t("move.blocked_" + reason)))
	aircraft.move_rejected.connect(func(_t): _show_message(Texts.t("move.rejected")))
	aircraft.hangar_started.connect(func(seconds: float): _show_message(Texts.t("hangar.started", [ceili(seconds)])))
	aircraft.loadout_changed.connect(_build_munition_buttons)
	aircraft.service_started.connect(func(seconds: float): _show_message(Texts.t("aircraft.service_started", [ceili(seconds)])))
	aircraft.serviced.connect(func(): _show_message(Texts.t("aircraft.serviced")))
	aircraft.parachute_opened.connect(func(): _show_message(Texts.t("aircraft.parachute")))
	aircraft.recovery_started.connect(func(seconds: float): _show_message(Texts.t("aircraft.recovery_started", [ceili(seconds)])))
	aircraft.ammo_shortage.connect(func(): _show_message(Texts.t("aircraft.ammo_shortage")))
	aircraft.state_changed.connect(func(_s): _refresh_card())
	aircraft.selected_changed.connect(func(_s): _refresh_card())
	aircraft.ammo_changed.connect(_refresh_buttons)
	aircraft.disabled.connect(_refresh_buttons)
	aircraft.munition_selected.connect(_on_munition_selected)
	_refresh_card()
	_refresh_buttons()


func _build_message_label() -> void:
	# Üst ortada, iki panelin arasında yarı saydam bant; uzun mesaj alt satıra geçer, boşken gizlenir.
	_message_panel = PanelContainer.new()
	_message_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.06, 0.08, 0.72)
	box.border_color = Color(UiTheme.ACCENT, 0.35)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	_message_panel.add_theme_stylebox_override("panel", box)
	_message_panel.anchor_left = 0.5
	_message_panel.anchor_right = 0.5
	_message_panel.offset_top = 10.0
	_message_panel.visible = false
	add_child(_message_panel)
	_message_label = Label.new()
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_font_size_override("font_size", MESSAGE_FONT_SIZE)
	_message_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_message_label.add_theme_constant_override("outline_size", 4)
	_message_panel.add_child(_message_label)


## İçeriden görünümün uçuş göstergesi (hız/irtifa kutuları, yapay ufuk) bu HUD ile gösterilir mi.
func is_cinematic() -> bool:
	return false


func shows_flight_hud() -> bool:
	return true


## Hedeflerin üstündeki 3D yazıların düzeni. Eski HUD yazılara dokunmaz (yeni HUD üst üste binenleri gizler).
func arrange_world_labels(_camera: Camera3D, _views: Array, _focus: Node2D) -> void:
	pass


func get_message() -> String:
	return _message_label.text


func _set_message(text: String) -> void:
	_message_label.text = text
	_message_panel.visible = text != ""
	var font: Font = _message_label.get_theme_font("font")
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, MESSAGE_FONT_SIZE).x > MESSAGE_MAX_WIDTH
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	_message_label.custom_minimum_size.x = MESSAGE_MAX_WIDTH if wide else 0.0
	_fit_message()


## Bant metne göre daralır ve ortada kalır (satır kırılınca yüksekliği bir sonraki karede oturur).
func _fit_message() -> void:
	var fit := _message_panel.get_combined_minimum_size()
	_message_panel.offset_left = -fit.x / 2.0
	_message_panel.offset_right = fit.x / 2.0
	_message_panel.offset_bottom = _message_panel.offset_top + fit.y


func _build_bottom_panel() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 0.0
	panel.offset_right = 0.0
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	_card_label = Label.new()
	_card_label.custom_minimum_size = Vector2(320, 0)
	row.add_child(_card_label)
	_button_row = HBoxContainer.new()
	_button_row.add_theme_constant_override("separation", 8)
	row.add_child(_button_row)
	hangar_button = Button.new()
	hangar_button.text = Texts.t("hangar.button")
	hangar_button.focus_mode = Control.FOCUS_NONE
	hangar_button.visible = false
	row.add_child(hangar_button)
	_build_munition_buttons()


## Yükleme değişince mühimmat düğmeleri yeniden kurulur.
func _build_munition_buttons() -> void:
	for button in _buttons.values():
		_button_row.remove_child(button)
		button.queue_free()
	_buttons.clear()
	for munition_id in _aircraft.get_ammo_ids():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _group
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_button_pressed.bind(munition_id))
		_button_row.add_child(button)
		_buttons[munition_id] = button
	_refresh_buttons()
	_on_munition_selected(_aircraft.selected_munition_id)


## Sağ üst: oyun süresi, hava durumu ve zaman düğmeleri (duraklat, 1x, 2x, 5x). Duraklatmada da kullanılabilir.
func _build_time_panel(weather_name: String) -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_top = 8.0
	panel.offset_right = -8.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.theme = UiTheme.compact()
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	_time_column = column
	_mission_label = Label.new()
	column.add_child(_mission_label)
	_time_label = Label.new()
	column.add_child(_time_label)
	var weather_label := Label.new()
	weather_label.text = Texts.t("hud.weather", [weather_name])
	column.add_child(weather_label)
	_objectives_label = Label.new()
	column.add_child(_objectives_label)
	var row := HBoxContainer.new()
	_speed_row = row
	column.add_child(row)
	for mode in _clock.get_modes():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _speed_group
		button.focus_mode = Control.FOCUS_NONE
		button.text = Texts.t("time.pause") if float(mode) == 0.0 else Texts.t("time.speed", [int(mode)])
		button.pressed.connect(func(): _clock.set_speed(float(mode)))
		row.add_child(button)
		_speed_buttons[float(mode)] = button
	abandon_button = Button.new()
	abandon_button.text = Texts.t("hud.abandon")
	abandon_button.focus_mode = Control.FOCUS_NONE
	column.add_child(abandon_button)
	abandon_dialog = ConfirmationDialog.new()
	abandon_dialog.title = Texts.t("hud.abandon")
	abandon_dialog.dialog_text = Texts.t("hud.abandon_confirm")
	abandon_dialog.ok_button_text = Texts.t("hud.abandon_ok")
	abandon_dialog.cancel_button_text = Texts.t("hud.abandon_cancel")
	abandon_dialog.confirmed.connect(func(): abandon_requested.emit())
	# Onay penceresi açıkken oyun durur; vazgeçilirse önceki hıza döner.
	abandon_dialog.canceled.connect(func(): _clock.set_speed(_speed_before_dialog))
	add_child(abandon_dialog)
	abandon_button.pressed.connect(_on_abandon_pressed)


func _on_abandon_pressed() -> void:
	_speed_before_dialog = _clock.multiplier
	_clock.set_speed(0.0)
	abandon_dialog.popup_centered()
	abandon_dialog.get_cancel_button().grab_focus()   # Enter yanlışlıkla görevi bitirmesin


func _refresh_speed_buttons() -> void:
	for mode in _speed_buttons:
		_speed_buttons[mode].set_pressed_no_signal(mode == _clock.multiplier)


func _process(_delta: float) -> void:
	if _clock == null:
		return
	if _message_panel.visible:
		_fit_message()
	if hangar_panel != null:
		var can_visit: bool = _aircraft.can_visit_hangar() and _controller.status == _controller.Status.RUNNING
		hangar_button.visible = can_visit
		# Sortiden dönünce yükleme penceresi kendiliğinden açılır (KURALLAR §135).
		if _aircraft.is_airborne():
			_flew = true
		elif _flew and can_visit and not hangar_panel.visible:
			_flew = false
			open_hangar(false)
		if hangar_panel.visible and not hangar_panel.forced and not can_visit:
			hangar_panel.close()
	if _aircraft.state == _aircraft.State.SERVICING:
		_refresh_card()
	var total := int(_clock.elapsed)
	var limit := int(_controller.get_time_limit())
	_time_label.text = Texts.t("hud.time", [total / 60, total % 60, limit / 60, limit % 60]) if limit > 0 \
		else Texts.t("hud.time_open", [total / 60, total % 60])
	var progress: Vector2i = _controller.get_objective_progress()
	var recon: bool = _controller.is_recon()
	_objectives_label.text = Texts.t("hud.detections" if recon else "hud.objectives", [progress.x, progress.y])
	if _controller.all_objectives_done() and _controller.status == _controller.Status.RUNNING:
		# Yedek uçak üsteyken "üsse dön" yanıltır: görev, yedekle kalkıp inince biter (KURALLAR §51).
		if _aircraft.needs_sortie and _aircraft.is_docked():
			# Yedek üste beklediği sürece ileti ekranda kalır (başka ileti bitince yeniden yazılır).
			if _aircraft.state == _aircraft.State.READY and get_message() == "":
				_objectives_announced = true
				_show_message(Texts.t("objectives.sortie_needed"))
		elif not _objectives_announced and not _aircraft.is_disabled:
			_objectives_announced = true
			var key := "objectives.recon_done" if recon else "objectives.done"
			if _controller.route != null:
				key = "result.reason.survey_done" if _aircraft.free_flight else "route.done"
			_show_message(Texts.t(key))


## Esc: en üstteki açık paneli kapatır (yardım, hangar penceresi, hedef bilgisi). Yedek uçak seçimi
## (zorunlu hangar) Esc ile kapanmaz.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if controls_help != null and controls_help.visible:
		controls_help.visible = false
	elif hangar_panel != null and hangar_panel.visible and not hangar_panel.forced:
		hangar_panel.close()
	elif target_info != null and target_info.visible:
		target_info.show_target(null)
	else:
		return
	get_viewport().set_input_as_handled()


func _on_button_pressed(munition_id: String) -> void:
	_aircraft.select_munition(munition_id)
	munition_picked.emit(munition_id)


func _on_munition_selected(munition_id: String) -> void:
	# Sinyalsiz basış öteki düğmeleri kendiliğinden bırakmaz: seçim kodla değişince (otomatik seçim, §169)
	# iki düğme birden seçili görünüyordu.
	for id: String in _buttons:
		_buttons[id].set_pressed_no_signal(id == munition_id)


func _refresh_card() -> void:
	var state_key := "state.ready"
	if _aircraft.state == _aircraft.State.MOVING:
		state_key = "state.moving"
	elif _aircraft.state == _aircraft.State.RETURNING:
		state_key = "state.returning"
	elif _aircraft.state == _aircraft.State.DISABLED:
		state_key = "state.disabled"
	var state_text := Texts.t(state_key)
	if _aircraft.state == _aircraft.State.SERVICING:
		var key := "state.servicing"
		if _aircraft.get_hangar_progress() >= 0.0:
			key = "state.hangar"
		elif _aircraft.is_collecting():
			key = "state.recovery"
		state_text = Texts.t(key, [ceili(_aircraft.get_service_remaining())])
	_card_label.text = Texts.t("hud.card", [_aircraft.display_name, state_text, _aircraft.hp, _aircraft.max_hp, int(_aircraft.energy)])


func _on_defense_fired(result: Dictionary) -> void:
	var text: String
	# Kimin vurduğu yazılır; tespit edilmemiş savunma adını vermez (yerini belli etmez, KURALLAR §23).
	var shooter := Texts.t("defense.unknown")
	for object in _air_defenses:
		if object.instance_id == result["defense_id"] and object.visible:
			shooter = str(result["defense_name"])
	if result["hit"]:
		text = Texts.t("defense.hit", [shooter, result["damage"], result["aircraft_hp"], result["aircraft_max_hp"]])
		if result["aircraft_disabled"]:
			text += "  " + Texts.t("aircraft.disabled")
	else:
		text = Texts.t("defense.miss", [shooter, int(result["hit_chance"])])
	_show_message(text)


func _refresh_buttons() -> void:
	for munition_id in _buttons:
		var button: Button = _buttons[munition_id]
		var ammo: int = _aircraft.get_ammo(munition_id)
		var munition: Dictionary = _catalog.get_munition(munition_id)
		button.text = Texts.t("hud.munition", [munition["display_name"], ammo,
			int(_aircraft.get_munition_range(munition_id, float(munition["game_stats"]["range"]))), int(munition["game_stats"]["base_hit_chance"])])
		button.disabled = ammo <= 0
		button.visible = not _aircraft.is_disabled   # düşen uçağın yükü gösterilmez


## Savunmanın vurulan parçası ve düşen kabiliyeti (KURALLAR §55).
func _part_text(result: Dictionary) -> String:
	var defense: Node2D = null
	for object in _air_defenses:
		if object.instance_id == result["target_id"]:
			defense = object
	if defense == null:
		return ""
	if result["part"] == "sensor":
		return Texts.t("attack.part_sensor_" + defense.sensor, [UiFormat.distance(defense.weapon_range), UiFormat.distance(defense.get_base_range())])
	return Texts.t("attack.part_launcher", [defense.fire_interval, defense.lock_seconds])


func _on_attack_resolved(result: Dictionary) -> void:
	if result["ok"] and not result["hit"]:
		_show_message(Texts.t("attack.miss", [result["target_name"], int(result["hit_chance"])]))
	elif result["ok"]:
		var text := Texts.t("attack.hit", [result["target_name"], result["damage"], result["target_hp"], result["target_max_hp"]])
		if result.has("part") and not result["target_disabled"]:
			text += "  " + _part_text(result)
		if result["target_disabled"]:
			text += "  " + Texts.t("attack.target_destroyed", [result["target_name"]])
		_show_message(text)
	elif result["reason"] == "out_of_range":
		_show_message(Texts.t("attack.out_of_range", [result["distance"], result["range"]]))
	elif result["reason"] == "beyond_camera":
		_show_message(Texts.t("attack.beyond_camera", [result["distance"], result["camera_range"]]))
	elif result["reason"] == "too_close":
		_show_message(Texts.t("attack.too_close", [UiFormat.distance(result["min_range"]), UiFormat.distance(result["distance"])]))
	else:
		_show_message(Texts.t("attack." + str(result["reason"])))


func _show_message(text: String) -> void:
	_set_message(text)
	_message_token += 1
	var token := _message_token
	await get_tree().create_timer(_message_seconds).timeout
	if token == _message_token:
		_set_message("")


func show_message(text: String) -> void:
	_show_message(text)


## Eğitim adımları (KURALLAR §79): eski HUD göstermez; ModernHud listeler.
func set_tasks(_texts: Array) -> void:
	pass


func set_task_states(_done: Array) -> void:
	pass


func show_mission_name(mission_name: String) -> void:
	_mission_label.text = mission_name


## Gösterge paneli, hedef bilgisi ve kontrol yardımını ekler. setup() sonrasında çağrılır.
## Ses ayarı sağ üst panelin altına eklenir (SfxPlayer kurulduktan sonra çağrılır).
func add_volume_control(control: Control) -> void:
	volume_control = control
	_time_column.add_child(control)


## Yükseklik düğmeleri zaman düğmelerinin altında durur.
func add_altitude_control(control: Control) -> void:
	_time_column.add_child(control)
	_time_column.move_child(control, _speed_row.get_index() + 1)


## Görüntü kalitesi seçimi ses ayarının altında durur.
func add_quality_control(control: Control) -> void:
	_time_column.add_child(control)


## Alt şeritteki "Hangar" düğmesi uçak yerdeyken görünür.
func setup_hangar(roster: RefCounted, stock_info: Callable) -> void:
	hangar_panel = HangarPanel.new()
	add_child(hangar_panel)
	hangar_panel.setup(roster, _catalog, _aircraft, stock_info)
	hangar_button.pressed.connect(func():
		if hangar_panel.visible:
			hangar_panel.close()
		else:
			open_hangar(false))
	hangar_panel.confirmed.connect(func(uid: String, new_loadout: Dictionary):
		_flew = false   # yedek uçak pistte başlar: "sortiden döndü" sayılıp pencere yeniden açılmaz
		hangar_panel.close()
		hangar_requested.emit(uid, new_loadout))
	hangar_panel.abandon_pressed.connect(func(): abandon_requested.emit())


func open_hangar(replacement: bool) -> void:
	hangar_panel.open(replacement)


func close_hangar() -> void:
	if hangar_panel != null:
		hangar_panel.close()


func is_replacement_open() -> bool:
	return hangar_panel.visible and hangar_panel.forced


## Uçak değişince gösterge paneli yeni uçağın ölçeklerini kullanır.
func set_aircraft_data(aircraft_data: Dictionary) -> void:
	instrument_panel.set_display(aircraft_data["instrument_display"])


func add_panels(clock: RefCounted, aircraft_data: Dictionary, weather: Dictionary, defenses: Array) -> void:
	_air_defenses = defenses
	instrument_panel = InstrumentPanel.new()
	add_child(instrument_panel)
	instrument_panel.setup(_aircraft, clock, aircraft_data["instrument_display"], weather, defenses)
	target_info = TargetInfoPanel.new()
	add_child(target_info)
	target_info.setup(_aircraft, _catalog)
	controls_help = ControlsHelp.new()
	add_child(controls_help)
	controls_help.setup()
	var help_button := Button.new()
	help_button.text = Texts.t("help.button")
	help_button.focus_mode = Control.FOCUS_NONE
	help_button.pressed.connect(controls_help.toggle)
	_time_column.add_child(help_button)
