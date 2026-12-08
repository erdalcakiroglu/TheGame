extends "res://scripts/ui/mission_hud.gd"
## Yeni görev HUD'u (UI/UX v2.0 §1–9, UI-07 / HUD-02–04). Yeni arayüz seçiliyken görev sahnesi bunu kurar;
## klasikte eski MissionHud açılır. Bütün oyun bağlantıları (mesajlar, saldırı ve savunma olayları, mühimmat
## seçimi, zaman hızı, görev içi hangar, görevi bırakma) eski sınıftan aynen devralınır; burada yalnız
## görsel yerleşim yeniden kurulur. Eski gösterge paneli görünmez kalıp veri kaynağı olarak çalışır: hız,
## irtifa, yön ve uyarılar eski HUD ile birebir aynıdır. Yapay ufuk gösterilmez (oyunda yunuslama/yatış verisi yok).
##
## Yerleşim (kenarlara bağlı bağımsız göstergeler): sol üst görev ve hedefler; üst orta yön şeridi, uyarılar
## ve mesajlar; sağ üst süre, zaman hızı ve hava; sol ve sağ orta hız ve irtifa şeritleri; sol alt uçak
## durumu; alt orta uçuş durumu; sağ alt ekipman ve Hangar. Ses ve görüntü ayarları Esc menüsündedir.

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")
const ValueTape := preload("res://scripts/ui/hud/value_tape.gd")
const HeadingTape := preload("res://scripts/ui/hud/heading_tape.gd")
const PauseMenu := preload("res://scripts/ui/hud/pause_menu.gd")
const RadarScope := preload("res://scripts/ui/radar_scope.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")

const MODERN_MESSAGE_WIDTH := 720.0   # 1080p referans

var root: Control                # bütün yeni göstergelerin kökü (tema burada)
var heading_tape: Control
var speed_tape: Control
var altitude_tape: Control
var warnings_row: HBoxContainer
var mission_box: PanelContainer
var timer_box: PanelContainer
var status_box: PanelContainer
var equipment_box: PanelContainer
var flight_state_label: Label
var aircraft_name_label: Label
var hull_bar: VBoxContainer
var energy_bar: VBoxContainer
var weather_label: Label
var empty_munitions_label: Label
var pause_menu: Control

var _right_column: VBoxContainer
var _status_margin: MarginContainer
var _munition_grid: GridContainer
var _warning_chips := {}         # "lock" | "threat" | "energy" -> StatusChip
var _speed_before_menu := 1.0
var _radar: Control


## Eski sınıfın setup'ı aşağıdaki kurulum metotlarını çağırır (yeniden tanımlananlar burada).
func setup(aircraft: Node2D, combat: RefCounted, catalog: RefCounted, ui_settings: Dictionary,
		defense_system: RefCounted, clock: RefCounted, weather_name: String, controller: RefCounted) -> void:
	root = Control.new()
	root.name = "ModernHudRoot"
	root.theme = UiThemeV2.get_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_frame()
	super.setup(aircraft, combat, catalog, ui_settings, defense_system, clock, weather_name, controller)
	pause_menu = PauseMenu.new()
	root.add_child(pause_menu)
	pause_menu.build()
	pause_menu.closed.connect(_on_menu_closed)
	pause_menu.controls_requested.connect(func():
		pause_menu.close()
		controls_help.visible = true)
	pause_menu.abandon_chosen.connect(func():
		pause_menu.close()   # önce eski hız geri gelir; onay penceresi o hızı saklar
		_on_abandon_pressed())


## İçeriden görünümün eski uçuş göstergesi (hız/irtifa kutuları, yapay ufuk) yeni HUD'da kullanılmaz.
func shows_flight_hud() -> bool:
	return false


# --- Yerleşim ----------------------------------------------------------------------------------------------------

func _build_frame() -> void:
	# Sol üst: görev
	var top_left := HudStyle.anchored(Control.PRESET_TOP_LEFT)
	root.add_child(top_left)
	mission_box = _panel(top_left)
	# Üst orta: yön şeridi, uyarılar, mesaj
	var top_center := HudStyle.anchored(Control.PRESET_CENTER_TOP)
	top_center.add_theme_constant_override("margin_top", HudStyle.px(12))
	top_center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(top_center)
	var center_column := VBoxContainer.new()
	center_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_column.alignment = BoxContainer.ALIGNMENT_BEGIN
	center_column.add_theme_constant_override("separation", HudStyle.px(6))
	top_center.add_child(center_column)
	heading_tape = HeadingTape.new()
	heading_tape.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center_column.add_child(heading_tape)
	warnings_row = HBoxContainer.new()
	warnings_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warnings_row.alignment = BoxContainer.ALIGNMENT_CENTER
	warnings_row.add_theme_constant_override("separation", HudStyle.px(8))
	center_column.add_child(warnings_row)
	for item in [["lock", StatusChip.Kind.FAILED, "danger"], ["threat", StatusChip.Kind.WARNING, "warning"],
			["energy", StatusChip.Kind.WARNING, "warning"]]:
		var chip: PanelContainer = StatusChip.make(item[1], "", item[2])
		chip.visible = false
		warnings_row.add_child(chip)
		_warning_chips[item[0]] = chip
	# Sağ üst: süre
	var top_right := HudStyle.anchored(Control.PRESET_TOP_RIGHT)
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(top_right)
	timer_box = _panel(top_right)
	# Sol orta: hız
	var left := HudStyle.anchored(Control.PRESET_CENTER_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(left)
	speed_tape = ValueTape.new()
	speed_tape.setup(Texts.t("hud2.speed"), Texts.t("hud2.speed_unit"), 10.0, 5)
	left.add_child(speed_tape)
	# Sağ orta: irtifa ve kademe düğmeleri
	var right := HudStyle.anchored(Control.PRESET_CENTER_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(right)
	_right_column = VBoxContainer.new()
	_right_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_column.add_theme_constant_override("separation", HudStyle.px(8))
	right.add_child(_right_column)
	altitude_tape = ValueTape.new()
	altitude_tape.mirrored = true
	altitude_tape.size_flags_horizontal = Control.SIZE_SHRINK_END
	altitude_tape.setup(Texts.t("hud2.altitude"), Texts.t("hud2.altitude_unit"), 100.0, 5)
	_right_column.add_child(altitude_tape)
	# Sol alt: uçak durumu (mini harita açıkken onun sağına kayar)
	_status_margin = HudStyle.anchored(Control.PRESET_BOTTOM_LEFT)
	_status_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_status_margin)
	status_box = _panel(_status_margin)
	status_box.custom_minimum_size.x = HudStyle.px(250)
	# Alt orta: uçuş durumu
	var bottom := HudStyle.anchored(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom)
	flight_state_label = HudStyle.label("", HudStyle.TEXT_SIZE + 3)
	flight_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(flight_state_label)
	# Sağ alt: ekipman
	var bottom_right := HudStyle.anchored(Control.PRESET_BOTTOM_RIGHT)
	bottom_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom_right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom_right)
	equipment_box = _panel(bottom_right)
	equipment_box.custom_minimum_size.x = HudStyle.px(250)
	equipment_box.resized.connect(_place_target_info)


func _panel(parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", HudStyle.panel_box())
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", HudStyle.px(4))
	panel.add_child(column)
	return panel


func _column(panel: PanelContainer) -> VBoxContainer:
	return panel.get_child(0) as VBoxContainer


## Mesaj bandı: yön şeridinin ve uyarıların altında; uzun mesaj alt satıra geçer, boşken gizlenir.
func _build_message_label() -> void:
	_message_panel = PanelContainer.new()
	_message_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_message_panel.add_theme_stylebox_override("panel", HudStyle.panel_box(0.55))
	_message_panel.visible = false
	warnings_row.get_parent().add_child(_message_panel)
	_message_label = HudStyle.label("", HudStyle.TEXT_SIZE, HudStyle.PRIMARY)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_panel.add_child(_message_label)


func _set_message(text: String) -> void:
	_message_label.text = text
	_message_panel.visible = text != ""
	var font: Font = _message_label.get_theme_font("font")
	var font_size := _message_label.get_theme_font_size("font_size")
	var limit := float(HudStyle.px(MODERN_MESSAGE_WIDTH))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > limit
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	_message_label.custom_minimum_size.x = limit if wide else 0.0


func _fit_message() -> void:
	pass   # bant kapta durur; kap ortalar


## Sol alt uçak durumu ve sağ alt ekipman (eski alt şeridin yerine).
func _build_bottom_panel() -> void:
	_card_label = Label.new()   # eski kart metni (testler ve eski metotlar için); gösterilmez
	_card_label.visible = false
	root.add_child(_card_label)
	var status := _column(status_box)
	aircraft_name_label = HudStyle.label("", HudStyle.TEXT_SIZE + 1)
	status.add_child(aircraft_name_label)
	hull_bar = StatBar.new()
	hull_bar.setup(Texts.t("hud2.hull"))
	status.add_child(hull_bar)
	energy_bar = StatBar.new()
	energy_bar.setup(Texts.t("hud2.energy"))
	status.add_child(energy_bar)
	var equipment := _column(equipment_box)
	equipment.add_child(HudStyle.label(Texts.t("hud2.equipment"), HudStyle.SMALL_SIZE, HudStyle.SECONDARY))
	_munition_grid = GridContainer.new()
	_munition_grid.columns = 2
	_munition_grid.add_theme_constant_override("h_separation", HudStyle.px(6))
	_munition_grid.add_theme_constant_override("v_separation", HudStyle.px(6))
	equipment.add_child(_munition_grid)
	empty_munitions_label = HudStyle.label(Texts.t("hud.no_munition"), HudStyle.SMALL_SIZE + 2, HudStyle.CAUTION)
	equipment.add_child(empty_munitions_label)
	_button_row = HBoxContainer.new()   # eski sınıfın alanı; yeni yerleşimde kullanılmaz
	hangar_button = Button.new()
	hangar_button.text = Texts.t("hangar.button")
	hangar_button.icon = UiIcons.texture("hangar", HudStyle.PRIMARY, 16)
	hangar_button.visible = false
	HudStyle.style_button(hangar_button)
	equipment.add_child(hangar_button)
	_build_munition_buttons()


## Mühimmat düğmeleri: kısa ad ve adet ("MAM-L ×2"), ayrıntı ipucunda. Yükleme değişince yeniden kurulur.
func _build_munition_buttons() -> void:
	for button in _buttons.values():
		button.get_parent().remove_child(button)
		button.queue_free()
	_buttons.clear()
	for munition_id in _aircraft.get_ammo_ids():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _group
		HudStyle.style_button(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_button_pressed.bind(munition_id))
		_munition_grid.add_child(button)
		_buttons[munition_id] = button
	_refresh_buttons()
	_on_munition_selected(_aircraft.selected_munition_id)


func _refresh_buttons() -> void:
	super._refresh_buttons()
	for munition_id in _buttons:
		var munition: Dictionary = _catalog.get_munition(munition_id)
		var stats: Dictionary = munition["game_stats"]
		var button: Button = _buttons[munition_id]
		button.text = Texts.t("hud2.munition", [munition["display_name"], _aircraft.get_ammo(munition_id)])
		button.tooltip_text = Texts.t("hud2.munition_tip", [munition["display_name"], int(stats["range"]),
			int(stats["base_hit_chance"])])
	var has_ammo := false
	for munition_id in _buttons:
		has_ammo = has_ammo or _aircraft.get_ammo(munition_id) > 0
	if empty_munitions_label != null:
		empty_munitions_label.visible = not has_ammo


## Sol üst görev, sağ üst süre/zaman hızı/hava. Görevi Bırak, yardım ve ayarlar Esc menüsündedir.
func _build_time_panel(weather_name: String) -> void:
	var mission := _column(mission_box)
	_mission_label = HudStyle.label("", HudStyle.TEXT_SIZE + 2)
	mission.add_child(_mission_label)
	_objectives_label = HudStyle.label("", HudStyle.TEXT_SIZE - 1, HudStyle.SECONDARY)
	mission.add_child(_objectives_label)
	var timer := _column(timer_box)
	_time_column = timer
	_time_label = HudStyle.label("", HudStyle.TEXT_SIZE + 5)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timer.add_child(_time_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", HudStyle.px(4))
	_speed_row = row
	timer.add_child(row)
	for mode in _clock.get_modes():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _speed_group
		button.text = Texts.t("hud2.pause") if float(mode) == 0.0 else Texts.t("hud2.speed_mode", [int(mode)])
		HudStyle.style_button(button)
		button.pressed.connect(func(): _clock.set_speed(float(mode)))
		row.add_child(button)
		_speed_buttons[float(mode)] = button
	weather_label = HudStyle.label(weather_name, HudStyle.SMALL_SIZE + 2, HudStyle.SECONDARY)
	weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timer.add_child(weather_label)
	var hint := HudStyle.label(Texts.t("hud2.esc_hint"), HudStyle.SMALL_SIZE, Color(HudStyle.SECONDARY, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timer.add_child(hint)
	# Görevi Bırak: eski düğme görünmez kalır (Esc menüsü aynı akışı çağırır); onay penceresi aynıdır.
	abandon_button = Button.new()
	abandon_button.visible = false
	root.add_child(abandon_button)
	abandon_button.pressed.connect(_on_abandon_pressed)
	abandon_dialog = ConfirmationDialog.new()
	abandon_dialog.theme = UiThemeV2.get_theme()
	abandon_dialog.title = Texts.t("hud.abandon")
	abandon_dialog.dialog_text = Texts.t("hud.abandon_confirm")
	abandon_dialog.dialog_autowrap = true
	abandon_dialog.min_size = Vector2i(HudStyle.px(560), 0)
	abandon_dialog.ok_button_text = Texts.t("hud.abandon_ok")
	abandon_dialog.cancel_button_text = Texts.t("hud.abandon_cancel")
	abandon_dialog.confirmed.connect(func(): abandon_requested.emit())
	abandon_dialog.canceled.connect(func(): _clock.set_speed(_speed_before_dialog))
	add_child(abandon_dialog)


## Gösterge paneli veri kaynağı olarak kurulur ama gösterilmez; hedef bilgisi ve yardım eskisi gibidir.
func add_panels(clock: RefCounted, aircraft_data: Dictionary, weather: Dictionary, defenses: Array) -> void:
	_air_defenses = defenses
	instrument_panel = InstrumentPanel.new()
	add_child(instrument_panel)
	instrument_panel.setup(_aircraft, clock, aircraft_data["instrument_display"], weather, defenses)
	instrument_panel.visible = false
	var wind: Dictionary = weather["wind"]
	weather_label.text = "%s · %s" % [weather_label.text, Texts.t("panel.wind_value",
		[int(wind["speed"]), InstrumentPanel.wind_name(float(wind["direction_deg"])), int(wind["direction_deg"])])]
	target_info = TargetInfoPanel.new()
	add_child(target_info)
	target_info.setup(_aircraft, _catalog)
	_place_target_info()
	controls_help = ControlsHelp.new()
	add_child(controls_help)
	controls_help.setup()


## Hedef bilgisi sağ altta, ekipman kutusunun üstünde açılır.
func _place_target_info() -> void:
	if target_info == null or equipment_box == null:
		return
	target_info.offset_right = -HudStyle.px(HudStyle.EDGE)
	target_info.offset_bottom = -(equipment_box.size.y + HudStyle.px(HudStyle.EDGE) + HudStyle.px(10))


func add_volume_control(control: Control) -> void:
	volume_control = control
	pause_menu.add_setting(Texts.t("settings.audio"), control)


func add_quality_control(control: Control) -> void:
	pause_menu.add_setting(Texts.t("settings.display"), control)


## Yükseklik kademesi irtifa şeridinin altında (Q / E ile aynı komut).
func add_altitude_control(control: Control) -> void:
	if control.get_child_count() > 0 and control.get_child(0) is Label:
		(control.get_child(0) as Label).visible = false
	for child in control.get_children():
		if child is Button:
			HudStyle.style_button(child as Button)
	control.size_flags_horizontal = Control.SIZE_SHRINK_END
	_right_column.add_child(control)


# --- Güncelleme --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	if _clock == null or instrument_panel == null:
		return
	var total := int(_clock.elapsed)
	var limit := int(_controller.get_time_limit())
	_time_label.text = Texts.t("hud2.time", [total / 60, total % 60, limit / 60, limit % 60])
	var progress: Vector2i = _controller.get_objective_progress()
	_objectives_label.text = Texts.t("hud2.detections" if _controller.is_recon() else "hud2.objectives", [progress.x, progress.y])
	speed_tape.set_value(instrument_panel.speed_kmh)
	altitude_tape.set_value(instrument_panel.altitude, UiFormat.group_digits(int(round(instrument_panel.altitude / 10.0)) * 10))
	heading_tape.set_heading(instrument_panel.heading_deg)
	_refresh_status()
	_refresh_warnings()
	_place_radar()


func _refresh_status() -> void:
	aircraft_name_label.text = str(_aircraft.display_name)
	var disabled: bool = _aircraft.is_disabled
	hull_bar.fill_color = HudStyle.CRITICAL if disabled else HudStyle.PRIMARY
	hull_bar.set_values(_aircraft.hp, _aircraft.max_hp, "%d%%" % _percent(_aircraft.hp, _aircraft.max_hp))
	energy_bar.fill_color = HudStyle.CAUTION if instrument_panel.energy_warning else HudStyle.PRIMARY
	energy_bar.set_values(_aircraft.energy, _aircraft.max_energy, "%d%%" % _percent(_aircraft.energy, _aircraft.max_energy))
	flight_state_label.text = instrument_panel.get_value_text("state").to_upper()
	flight_state_label.add_theme_color_override("font_color", HudStyle.CRITICAL if disabled else HudStyle.PRIMARY)


static func _percent(current: float, maximum: float) -> int:
	return int(round(current / maximum * 100.0)) if maximum > 0.0 else 0


## Kritik uyarılar durum sürdükçe kalır (kilitlenme > tehdit > enerji); metin ve ikonla.
func _refresh_warnings() -> void:
	var lock: PanelContainer = _warning_chips["lock"]
	lock.visible = instrument_panel.lock_warning
	if lock.visible:
		lock.setup(StatusChip.Kind.FAILED, Texts.t("hud2.warn_lock", [instrument_panel.lock_seconds]), "danger")
	var threat: PanelContainer = _warning_chips["threat"]
	threat.visible = instrument_panel.threat_warning and not instrument_panel.lock_warning
	if threat.visible and threat.get_text() == "":
		threat.setup(StatusChip.Kind.WARNING, Texts.t("hud2.warn_threat"), "warning")
	var energy: PanelContainer = _warning_chips["energy"]
	energy.visible = instrument_panel.energy_warning
	if energy.visible and energy.get_text() == "":
		energy.setup(StatusChip.Kind.WARNING, Texts.t("hud2.warn_energy"), "warning")


## Sahnenin eklediği radar (iç görünümde) sol altta durur; açıkken uçak durumu onun sağına kayar.
func _place_radar() -> void:
	if _radar == null:
		for child in get_children():
			if child.get_script() == RadarScope:
				_radar = child
		if _radar == null:
			return
		var radar_size := Vector2(_radar.offset_right - _radar.offset_left, _radar.offset_bottom - _radar.offset_top)
		_radar.offset_left = HudStyle.px(HudStyle.EDGE)
		_radar.offset_right = _radar.offset_left + radar_size.x
		_radar.offset_bottom = -HudStyle.px(HudStyle.EDGE)
		_radar.offset_top = _radar.offset_bottom - radar_size.y
	var shift := int(_radar.offset_right) + HudStyle.px(12) - HudStyle.px(HudStyle.EDGE) if _radar.visible else 0
	_status_margin.add_theme_constant_override("margin_left", HudStyle.px(HudStyle.EDGE) + shift)


# --- Esc menüsü --------------------------------------------------------------------------------------------------

## Esc: önce açık panel kapanır (yardım, hangar, hedef bilgisi; eski sıra); yoksa menü açılır ve oyun durur.
## Zorunlu yedek uçak seçimi açıkken ve görev bittikten sonra menü açılmaz.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	var panel_open: bool = (controls_help != null and controls_help.visible) or (target_info != null and target_info.visible) \
		or (hangar_panel != null and hangar_panel.visible and not hangar_panel.forced)
	if panel_open:
		super._unhandled_input(event)
		return
	if pause_menu.visible or (hangar_panel != null and hangar_panel.visible) or abandon_dialog.visible:
		return
	if _controller.status != _controller.Status.RUNNING:
		return
	get_viewport().set_input_as_handled()
	open_menu()


func open_menu() -> void:
	_speed_before_menu = _clock.multiplier
	_clock.set_speed(0.0)
	pause_menu.open()


func _on_menu_closed() -> void:
	_clock.set_speed(_speed_before_menu)
