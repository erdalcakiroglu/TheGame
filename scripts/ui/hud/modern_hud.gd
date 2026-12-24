extends "res://scripts/ui/mission_hud.gd"
## Yeni görev HUD'u (UI/UX v2.0 §1–9, UI-07 / HUD-02–05). Görev sahnesi bunu kurar
## (MissionHud tek başına artık kurulmaz). Bütün oyun bağlantıları (mesajlar, saldırı ve savunma olayları, mühimmat
## seçimi, zaman hızı, görev içi hangar, görevi bırakma) eski sınıftan aynen devralınır; burada yalnız
## görsel yerleşim yeniden kurulur. Eski gösterge paneli görünmez kalıp veri kaynağı olarak çalışır: hız,
## irtifa, yön ve uyarılar eski HUD ile birebir aynıdır. Yapay ufuk gösterilmez (oyunda yunuslama/yatış verisi yok).
##
## Yerleşim (HUD 2.0, KURALLAR §184; kenarlara bağlı bağımsız göstergeler): sol üst görev adı ve hedef sayacı;
## üst orta yön şeridi, uyarılar ve mesajlar; sağ üst süre, zaman hızı ve hava; sol ve sağ orta hız ve irtifa
## şeritleri; sol alt mini harita ve uçak durumu; alt orta uçuş durumu; sağ alt ekipman, Hangar ve kısayol satırı
## (Harita, Üsse Dön, Menü). Göstergeler zeminsizdir; üst ve alt kenar karartması okunurluğu sağlar. Yer daralınca
## üst satırlar alt alta geçer, kısayol açıklamaları gizlenir. Ses, görüntü ve HUD ayarları Esc menüsündedir.
##
## Modlar (§6): Tab Minimal → Standart → Detaylı; B sinematik mod (HUD ve uyarılar gizli, Esc çalışır) ve
## geri dönüş. Mod, renk teması, ölçek ve mini harita `options.json`'da saklanır; sinematik mod saklanmaz.
## Mini harita (HUD-06): sahnenin radar ekranı her kamera görünümünde sol altta (Standart ve Detaylı); N ile
## kapanır/açılır. Dünya etiketleri: üst üste binen hedef yazılarından önemli olan kalır (WorldLabels).

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")
const ValueTape := preload("res://scripts/ui/hud/value_tape.gd")
const HeadingTape := preload("res://scripts/ui/hud/heading_tape.gd")
const PauseMenu := preload("res://scripts/ui/hud/pause_menu.gd")
const RadarScope := preload("res://scripts/ui/radar_scope.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const HudBar := preload("res://scripts/ui/hud/hud_bar.gd")
const HudShade := preload("res://scripts/ui/hud/hud_shade.gd")
const ShortcutRow := preload("res://scripts/ui/hud/shortcut_row.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const WorldLabels := preload("res://scripts/ui/hud/world_labels.gd")

const MODERN_MESSAGE_WIDTH := 720.0   # 1080p referans
const DEFAULT_MODE := HudStyle.DEFAULT_MODE_ID
const DEFAULT_COLOR := HudStyle.DEFAULT_COLOR_ID
const DEFAULT_SCALE := HudStyle.DEFAULT_SCALE
const DEFAULT_MINIMAP := HudStyle.DEFAULT_MINIMAP_ID
const MINIMAP_MIN_RADIUS := 48.0   # yer darsa mini harita bu kadar küçülebilir
const CINEMATIC := "cinematic"
const HINT_SECONDS := 3.0             # sinematik mod ipucunun ekranda kalma süresi (gerçek saniye)
const STATUS_WIDTH := 250.0
const STATE_LINE := 56.0             # uçuş durumunun iki yanındaki çizgi
const ROW_GAP := 16.0                # üst satırlarla yön şeridi arasındaki en az boşluk
const TASK_WIDTH := 300.0            # eğitim adım listesinin genişliği (1080p referans)
const STATUS_WIDTH_COMPACT := 190.0

var root: Control                # bütün yeni göstergelerin kökü (tema ve ölçek burada)
var heading_tape: Control
var speed_tape: Control
var altitude_tape: Control
var warnings_row: HBoxContainer
var mission_box: PanelContainer
var task_labels: Array = []      # eğitim adımları (KURALLAR §79); eğitim dışı görevde boş
var _task_texts: Array = []
var _mission_column: VBoxContainer
var timer_box: PanelContainer
var status_box: PanelContainer
var equipment_box: PanelContainer
var flight_state_label: Label
var aircraft_name_label: Label
var hull_bar: VBoxContainer
var energy_bar: VBoxContainer
var weather_label: Label
var empty_munitions_label: Label
var details_box: VBoxContainer   # Detaylı mod: üs mesafesi ve uçuş süresi
var cinematic_hint: Label
var alert_band: PanelContainer   # pusulanın altında kritik enerji bandı: uyarı ve önerilen eylem
var _alert_label: Label
var _alert_action: HBoxContainer
var shortcut_row: HBoxContainer  # sağ alt: Harita, Üsse Dön, Menü
var state_row: HBoxContainer     # alt orta: çizgi, uçuş durumu, çizgi
var title_row: BoxContainer      # görev adı ve hedef sayacı (yer darsa alt alta)
var clock_row: BoxContainer      # süre, zaman hızı ve hava (yer darsa alt alta)
var pause_menu: Control
var mode := DEFAULT_MODE         # minimal | standard | detailed | cinematic
var color_id := DEFAULT_COLOR
var hud_scale := DEFAULT_SCALE   # yüzde
var minimap := DEFAULT_MINIMAP   # off | normal | large
var sensor_view := HudStyle.DEFAULT_SENSOR_ID   # hedef görüntüsü penceresi: off | auto | camera | thermal
var hidden_labels := 0           # son karede üst üste bindiği için gizlenen dünya etiketi
var mode_buttons := {}           # Esc menüsündeki HUD ayarı düğmeleri
var color_buttons := {}
var scale_buttons := {}
var minimap_buttons := {}
var sensor_buttons := {}
var guides := false              # yardımcı çizgiler (menzil yayları, sensör ve kamera alanı); sahne her karede okur
var guides_alpha := HudStyle.DEFAULT_GUIDE_ALPHA   # yüzde
var guides_buttons := {}
var guides_alpha_buttons := {}
var reset_button: Button

var _right_column: VBoxContainer
var _bottom_right_column: VBoxContainer
var _title_separator: Control
var _altitude_row: HBoxContainer
var altitude_levels: VBoxContainer   # yükseklik kademeleri: baş harfli dikey düğmeler, en yüksek üstte
var _time_row: BoxContainer
var _top_left_column: VBoxContainer    # görev kutusu ve altında harita düğmeleri
var _top_right_column: VBoxContainer   # süre kutusu ve altında hedef görüntüsü penceresi
var _status_margin: MarginContainer
var _munition_grid: GridContainer
var _warning_chips := {}         # "lock" | "terrain" | "threat" | "energy" -> StatusChip
var _detail_values := {}         # "base" | "endurance" -> Label
var _speed_before_menu := 1.0
var _radar: Control
var _mode_before_cinematic := DEFAULT_MODE
var _hud_settings_box: Control
var _hint_tween: Tween
var _minimap_last := DEFAULT_MINIMAP   # N ile yeniden açılınca dönülecek boy


## Eski sınıfın setup'ı aşağıdaki kurulum metotlarını çağırır (yeniden tanımlananlar burada).
func setup(aircraft: Node2D, combat: RefCounted, catalog: RefCounted, ui_settings: Dictionary,
		defense_system: RefCounted, clock: RefCounted, weather_name: String, controller: RefCounted) -> void:
	mode = OptionsService.load_hud_mode(HudStyle.MODES, DEFAULT_MODE)
	color_id = OptionsService.load_hud_color(HudStyle.COLOR_IDS, DEFAULT_COLOR)
	hud_scale = OptionsService.load_hud_scale(HudStyle.SCALES, DEFAULT_SCALE)
	minimap = OptionsService.load_hud_minimap(HudStyle.MINIMAP_IDS, DEFAULT_MINIMAP)
	_minimap_last = minimap if minimap != "off" else DEFAULT_MINIMAP
	sensor_view = OptionsService.load_hud_sensor(HudStyle.SENSOR_IDS, HudStyle.DEFAULT_SENSOR_ID)
	guides = OptionsService.load_hud_guides(HudStyle.DEFAULT_GUIDES_ID == "on")
	guides_alpha = OptionsService.load_hud_guides_alpha(HudStyle.GUIDE_ALPHAS, HudStyle.DEFAULT_GUIDE_ALPHA)
	HudStyle.primary = HudStyle.color_of(color_id)
	root = Control.new()
	root.name = "ModernHudRoot"
	root.theme = UiThemeV2.get_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.add_child(HudShade.new())
	_build_frame()
	super.setup(aircraft, combat, catalog, ui_settings, defense_system, clock, weather_name, controller)
	cinematic_hint = HudStyle.label(Texts.t("hud2.cinematic_hint"), HudStyle.TEXT_SIZE, HudStyle.SECONDARY)
	cinematic_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	cinematic_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cinematic_hint.offset_top = HudStyle.px(HudStyle.EDGE)
	cinematic_hint.theme = UiThemeV2.get_theme()
	cinematic_hint.visible = false
	add_child(cinematic_hint)
	# Esc menüsü ölçeklenmez (HUD ölçeği yalnız göstergeler içindir).
	pause_menu = PauseMenu.new()
	pause_menu.theme = UiThemeV2.get_theme()
	add_child(pause_menu)
	pause_menu.build()
	pause_menu.closed.connect(_on_menu_closed)
	pause_menu.controls_requested.connect(func():
		pause_menu.close()
		controls_help.visible = true)
	pause_menu.save_exit_chosen.connect(func(): save_exit_requested.emit())   # oyun durmuş kalır
	if _controller.free_flight:
		pause_menu.abandon_button.text = Texts.t("explore.exit")
	pause_menu.abandon_chosen.connect(func():
		if _controller.free_flight:
			abandon_requested.emit()
			return
		pause_menu.close()   # önce eski hız geri gelir; onay penceresi o hızı saklar
		_on_abandon_pressed())
	_build_hud_settings()
	set_mode(mode)
	_apply_scale()


## İçeriden görünümün eski uçuş göstergesi (hız/irtifa kutuları, yapay ufuk) yeni HUD'da kullanılmaz.
func is_cinematic() -> bool:
	return mode == CINEMATIC


func shows_flight_hud() -> bool:
	return false


# --- Yerleşim ----------------------------------------------------------------------------------------------------

func _build_frame() -> void:
	# Sol üst: görev
	var top_left := HudStyle.anchored(Control.PRESET_TOP_LEFT)
	root.add_child(top_left)
	_top_left_column = VBoxContainer.new()
	_top_left_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_left_column.add_theme_constant_override("separation", HudStyle.px(8))
	top_left.add_child(_top_left_column)
	mission_box = _panel(_top_left_column, true)
	mission_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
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
	alert_band = _build_alert()
	center_column.add_child(alert_band)
	center_column.move_child(alert_band, warnings_row.get_index())
	_warning_chips["energy"] = alert_band
	for item in [["lock", StatusChip.Kind.FAILED, "danger"], ["terrain", StatusChip.Kind.WARNING, "warning"],
			["threat", StatusChip.Kind.WARNING, "warning"]]:
		var chip: PanelContainer = StatusChip.make(item[1], "", item[2])
		chip.visible = false
		warnings_row.add_child(chip)
		_warning_chips[item[0]] = chip
	# Sağ üst: süre
	var top_right := HudStyle.anchored(Control.PRESET_TOP_RIGHT)
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.grow_vertical = Control.GROW_DIRECTION_END
	root.add_child(top_right)
	_top_right_column = VBoxContainer.new()
	_top_right_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right_column.add_theme_constant_override("separation", HudStyle.px(8))
	top_right.add_child(_top_right_column)
	timer_box = _panel(_top_right_column, true)
	timer_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	# Sol orta: hız
	var left := HudStyle.anchored(Control.PRESET_CENTER_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(left)
	speed_tape = ValueTape.new()
	speed_tape.setup(Texts.t("hud2.speed"), Texts.t("hud2.speed_unit"), 5.0, 4)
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
	altitude_tape.setup(Texts.t("hud2.altitude"), Texts.t("hud2.altitude_unit"), 10.0, 4)
	_altitude_row = HBoxContainer.new()   # irtifa şeridi ve yanında dikey kademe sütunu
	_altitude_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_altitude_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	_altitude_row.add_theme_constant_override("separation", HudStyle.px(10))
	_right_column.add_child(_altitude_row)
	_altitude_row.add_child(altitude_tape)
	# Sol alt: uçak durumu (radar açıkken onun sağına kayar)
	_status_margin = HudStyle.anchored(Control.PRESET_BOTTOM_LEFT)
	_status_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_status_margin)
	status_box = _panel(_status_margin, true)
	status_box.custom_minimum_size.x = HudStyle.px(STATUS_WIDTH)
	_column(status_box).add_theme_constant_override("separation", HudStyle.px(3))
	# Alt orta: uçuş durumu
	var bottom := HudStyle.anchored(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom)
	state_row = HBoxContainer.new()
	state_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_row.alignment = BoxContainer.ALIGNMENT_CENTER
	state_row.add_theme_constant_override("separation", HudStyle.px(24))
	bottom.add_child(state_row)
	state_row.add_child(_state_line())
	flight_state_label = HudStyle.title("", HudStyle.TEXT_SIZE, HudStyle.NORMAL)
	flight_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_row.add_child(flight_state_label)
	state_row.add_child(_state_line())
	# Sağ alt: ekipman
	var bottom_right := HudStyle.anchored(Control.PRESET_BOTTOM_RIGHT)
	bottom_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom_right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom_right)
	_bottom_right_column = VBoxContainer.new()
	_bottom_right_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_right_column.add_theme_constant_override("separation", HudStyle.px(12))
	bottom_right.add_child(_bottom_right_column)
	equipment_box = _panel(_bottom_right_column)
	equipment_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipment_box.custom_minimum_size.x = HudStyle.px(STATUS_WIDTH)
	shortcut_row = ShortcutRow.new()
	shortcut_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	_bottom_right_column.add_child(shortcut_row)
	shortcut_row.add_item("menu", &"ui_cancel", HudStyle.upper(Texts.t("hud2.key_menu")), _on_menu_shortcut)
	_bottom_right_column.resized.connect(_place_target_info)


## Kritik enerji bandı (KURALLAR §185): koyu zemin, solda kritik renkli şerit; uyarı metni ve "U — Üsse dön".
func _build_alert() -> PanelContainer:
	var band := PanelContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	band.visible = false
	var box := StyleBoxFlat.new()
	box.bg_color = Color(HudStyle.ALERT, 0.94)
	box.border_color = HudStyle.CRITICAL
	box.border_width_left = HudStyle.px(4)
	box.set_corner_radius_all(HudStyle.px(3))
	box.content_margin_left = HudStyle.px(22)
	box.content_margin_right = HudStyle.px(26)
	box.content_margin_top = HudStyle.px(6)
	box.content_margin_bottom = HudStyle.px(6)
	band.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", HudStyle.px(36))
	band.add_child(row)
	_alert_label = HudStyle.title("", HudStyle.TEXT_SIZE + 1, HudStyle.CRITICAL)
	row.add_child(_alert_label)
	_alert_action = HBoxContainer.new()
	_alert_action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_action.add_theme_constant_override("separation", HudStyle.px(12))
	row.add_child(_alert_action)
	_alert_action.add_child(ShortcutRow.key_cap(&"return_home"))
	_alert_action.add_child(HudStyle.title(HudStyle.upper(Texts.t("hud2.key_return")), HudStyle.SMALL_SIZE + 1))
	return band


## Enerji uyarısı sürdükçe bant kalır. Eylem önerisi yalnız üsse dönüş komutu varsa ve uçak zaten dönmüyorsa görünür.
func _show_alert(on: bool) -> void:
	alert_band.visible = on
	if not on:
		return
	_alert_label.text = "%s %d%%" % [Texts.t("hud2.warn_energy"), _percent(_aircraft.energy, _aircraft.max_energy)]
	_alert_action.visible = shortcut_row.items.has("return") and not _aircraft.is_returning_to_base()


func _state_line() -> ColorRect:
	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = Color(HudStyle.SECONDARY, 0.55)
	line.custom_minimum_size = Vector2(HudStyle.px(STATE_LINE), 1)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## open: zeminsiz kutu (kenar karartmasının üstünde duran göstergeler); kapalıysa koyu panel (ekipman).
func _panel(parent: Control, open := false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if open else HudStyle.panel_box())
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
	_message_label = HudStyle.label("", HudStyle.TEXT_SIZE)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_panel.add_child(_message_label)


func _set_message(text: String) -> void:
	_message_label.text = text
	_message_panel.visible = text != ""
	var font: Font = _message_label.get_theme_font("font")
	var font_size := _message_label.get_theme_font_size("font_size")
	# Bant, yan sütunların (hız şeridi; irtifa şeridi ve kademe düğmeleri) arasındaki koridordan taşmaz.
	var side := maxf(_right_column.size.x, speed_tape.size.x) + HudStyle.px(HudStyle.EDGE) + HudStyle.px(ROW_GAP)
	var limit := minf(float(HudStyle.px(MODERN_MESSAGE_WIDTH)), maxf(root.size.x - side * 2.0, float(HudStyle.px(240))))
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
	aircraft_name_label = HudStyle.title("", HudStyle.SMALL_SIZE - 1, HudStyle.SECONDARY)
	status.add_child(aircraft_name_label)
	hull_bar = HudBar.new()
	hull_bar.setup(Texts.t("hud2.hull"), true)
	status.add_child(hull_bar)
	energy_bar = HudBar.new()
	energy_bar.setup(Texts.t("hud2.energy"), true)
	status.add_child(energy_bar)
	details_box = VBoxContainer.new()
	details_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details_box.add_theme_constant_override("separation", 0)
	status.add_child(details_box)
	for key in ["base", "endurance"]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.visible = not (key == "base" and _aircraft.free_flight)
		row.add_child(HudStyle.label(Texts.t("hud2." + key), HudStyle.SMALL_SIZE, HudStyle.SECONDARY))
		var value := HudStyle.label("", HudStyle.SMALL_SIZE + 1)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		details_box.add_child(row)
		_detail_values[key] = value
	var equipment := _column(equipment_box)
	equipment.add_child(HudStyle.label(Texts.t("hud2.equipment"), HudStyle.SMALL_SIZE, HudStyle.SECONDARY))
	_munition_grid = GridContainer.new()
	_munition_grid.columns = 2
	_munition_grid.add_theme_constant_override("h_separation", HudStyle.px(6))
	_munition_grid.add_theme_constant_override("v_separation", HudStyle.px(6))
	equipment.add_child(_munition_grid)
	empty_munitions_label = HudStyle.label(Texts.t("hud.no_munition"), HudStyle.SMALL_SIZE + 2, HudStyle.CAUTION)
	equipment.add_child(empty_munitions_label)
	hangar_button = Button.new()
	hangar_button.text = Texts.t("hangar.button")
	hangar_button.icon = UiIcons.texture("hangar", HudStyle.SECONDARY, 16)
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
		button.tooltip_text = Texts.t("hud2.munition_tip", [munition["display_name"], int(_aircraft.get_munition_range(munition_id, float(stats["range"]))),
			int(stats["base_hit_chance"])])
	var has_ammo := false
	for munition_id in _buttons:
		has_ammo = has_ammo or _aircraft.get_ammo(munition_id) > 0
	if empty_munitions_label != null:
		empty_munitions_label.visible = not has_ammo


## Sol üst görev, sağ üst süre/zaman hızı/hava. Görevi Bırak, yardım ve ayarlar Esc menüsündedir.
func _build_time_panel(weather_name: String) -> void:
	var mission := _column(mission_box)
	_mission_column = mission
	title_row = BoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", HudStyle.px(14))
	mission.add_child(title_row)
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation", HudStyle.px(14))
	title_row.add_child(name_row)
	var accent := ColorRect.new()   # görev vurgusu
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent.color = HudStyle.REFERENCE
	accent.custom_minimum_size = Vector2(HudStyle.px(4), HudStyle.px(26))
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(accent)
	_mission_label = HudStyle.title("", HudStyle.TEXT_SIZE + 5)
	name_row.add_child(_mission_label)
	var count_row := HBoxContainer.new()
	count_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_row.add_theme_constant_override("separation", HudStyle.px(14))
	count_row.visible = not _controller.free_flight
	title_row.add_child(count_row)
	var separator := ColorRect.new()
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	separator.color = Color(HudStyle.SECONDARY, 0.6)
	separator.custom_minimum_size = Vector2(1, HudStyle.px(22))
	separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_row.add_child(separator)
	_title_separator = separator
	_objectives_label = HudStyle.label("", HudStyle.TEXT_SIZE, HudStyle.SECONDARY)
	count_row.add_child(_objectives_label)
	_objectives_label.visible = not _controller.free_flight
	if _controller.route != null:
		var board := preload("res://scripts/ui/hud/route_board.gd").new()
		board.name = "RouteBoard"
		mission.add_child(board)
		board.setup(_controller.route, _aircraft)
	var timer := _column(timer_box)
	_time_column = timer
	clock_row = BoxContainer.new()
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_row.add_theme_constant_override("separation", HudStyle.px(16))
	timer.add_child(clock_row)
	var time_row := BoxContainer.new()
	_time_row = time_row
	time_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	time_row.add_theme_constant_override("separation", HudStyle.px(14))
	clock_row.add_child(time_row)
	_time_label = HudStyle.label("", HudStyle.TEXT_SIZE + 5)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	time_row.add_child(_time_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", HudStyle.px(4))
	_speed_row = row
	time_row.add_child(row)
	for speed in _clock.get_modes():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _speed_group
		button.text = Texts.t("hud2.pause") if float(speed) == 0.0 else Texts.t("hud2.speed_mode", [int(speed)])
		HudStyle.style_button(button)
		button.pressed.connect(func(): _clock.set_speed(float(speed)))
		row.add_child(button)
		_speed_buttons[float(speed)] = button
	weather_label = HudStyle.label(weather_name, HudStyle.SMALL_SIZE, HudStyle.SECONDARY)
	weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weather_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	clock_row.add_child(weather_label)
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
	controls_help.set_text_key("help.text_modern")


## Hedef görüntüsü penceresi (KURALLAR §66) süre kutusunun altında, sağa yaslı; HUD ölçeği ve rengiyle birlikte.
## Eğitim adımlarını görev kutusunda, hedef sayacının altında listeler. Sıradaki adım belirgin, öbürleri soluktur.
func set_tasks(texts: Array) -> void:
	_task_texts = texts.duplicate()
	for label in task_labels:
		label.queue_free()
	task_labels.clear()
	for text in _task_texts:
		var label := HudStyle.label("", HudStyle.TEXT_SIZE - 1, HudStyle.SECONDARY)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = HudStyle.px(TASK_WIDTH)
		_mission_column.add_child(label)
		task_labels.append(label)
	var none: Array = []
	none.resize(_task_texts.size())
	none.fill(false)
	set_task_states(none)


func set_task_states(done: Array) -> void:
	var current := done.find(false)
	for i in task_labels.size():
		var finished: bool = i < done.size() and bool(done[i])
		task_labels[i].text = ("[x] " if finished else "[ ] ") + str(_task_texts[i])
		task_labels[i].add_theme_color_override("font_color", HudStyle.primary if i == current else HudStyle.SECONDARY)


func add_target_window(window: Control) -> void:
	window.size_flags_horizontal = Control.SIZE_SHRINK_END
	_top_right_column.add_child(window)


## Hedef bilgisi sağ altta, ekipman kutusunun üstünde açılır (HUD ölçeğiyle birlikte).
func _place_target_info() -> void:
	if target_info == null or equipment_box == null:
		return
	var s := effective_scale()
	var box := HudStyle.panel_box()
	box.set_content_margin_all(HudStyle.px(10) * s)
	target_info.apply_hud_style(UiThemeV2.get_theme(), box, int(round(HudStyle.px(HudStyle.SMALL_SIZE + 1) * s)), HudStyle.SECONDARY)
	target_info.offset_right = -HudStyle.px(HudStyle.EDGE) * s
	target_info.offset_bottom = -(_bottom_right_column.size.y + HudStyle.px(HudStyle.EDGE) + HudStyle.px(10)) * s


func add_volume_control(control: Control) -> void:
	volume_control = control
	pause_menu.add_setting(Texts.t("settings.audio"), control)
	_keep_hud_settings_last()


func add_quality_control(control: Control) -> void:
	pause_menu.add_setting(Texts.t("settings.display"), control)
	_keep_hud_settings_last()


## Büyük haritanın "Harita" ve "Üsse Dön" düğmeleri kısayol satırında durur (HUD ölçeği, rengi ve modlarıyla
## birlikte). Haritanın kendi düğmeleri gizlenir; satırdaki öğeler onların işlevini çağırır.
func add_map_buttons(box: Control) -> void:
	var holder := Control.new()   # sahne düğme kutusunun görünürlüğünü her karede yeniler; gizli kapta durur
	holder.visible = false
	root.add_child(holder)
	box.get_parent().remove_child(box)
	holder.add_child(box)
	var keys := [["map", &"tactical_map", "hud2.key_map"], ["return", &"return_home", "hud2.key_return"]]
	for i in mini(keys.size(), box.get_child_count()):
		var source := box.get_child(i) as Button
		if source != null:
			shortcut_row.add_item(keys[i][0], keys[i][1], HudStyle.upper(Texts.t(keys[i][2])), func(): source.pressed.emit())
	shortcut_row.move_child(shortcut_row.items["menu"], -1)


## Kısayol satırındaki Menü: Esc ile aynı koşullarda duraklatma menüsünü açar.
func _on_menu_shortcut() -> void:
	if pause_menu.visible or (hangar_panel != null and hangar_panel.visible) or abandon_dialog.visible:
		return
	if _controller.status != _controller.Status.RUNNING:
		return
	open_menu()


func show_mission_name(mission_name: String) -> void:
	_mission_label.text = HudStyle.upper(mission_name)


## Yükseklik kademeleri irtifa şeridinin yanında dikey sütundur: baş harfli düğmeler, en yüksek kademe üstte,
## tam ad ipucunda (Q / E ile aynı komut). Denetimin kendisi gizli kapta durur; düğmeleri sütuna taşınır.
func add_altitude_control(control: Control) -> void:
	var holder := Control.new()
	holder.visible = false
	root.add_child(holder)
	if control.get_parent() != null:
		control.get_parent().remove_child(control)
	holder.add_child(control)
	altitude_levels = VBoxContainer.new()
	altitude_levels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	altitude_levels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	altitude_levels.add_theme_constant_override("separation", HudStyle.px(3))
	_altitude_row.add_child(altitude_levels)
	var buttons: Array = control.buttons
	for i in range(buttons.size() - 1, -1, -1):
		var button: Button = buttons[i]
		button.get_parent().remove_child(button)
		button.tooltip_text = button.text
		button.text = HudStyle.initials(button.text)
		button.set_meta(&"hud_compact", true)   # küçük düğme; renk teması değişince de küçük kalır
		HudStyle.style_button(button)
		altitude_levels.add_child(button)


# --- Modlar, renk ve ölçek (HUD-05) ------------------------------------------------------------------------------

## minimal | standard | detailed | cinematic. Sinematikte HUD ve uyarılar gizlenir; Esc menüsü çalışır.
func set_mode(new_mode: String) -> void:
	if new_mode != CINEMATIC and not HudStyle.MODES.has(new_mode):
		return
	if new_mode == CINEMATIC and mode != CINEMATIC:
		_mode_before_cinematic = mode
	mode = new_mode
	var cinematic := mode == CINEMATIC
	var minimal := mode == "minimal"
	root.visible = not cinematic
	heading_tape.visible = not minimal
	speed_tape.set_compact(minimal)
	altitude_tape.set_compact(minimal)
	aircraft_name_label.visible = not minimal
	weather_label.visible = not minimal
	shortcut_row.visible = not minimal
	details_box.visible = mode == "detailed"
	_apply_extras()
	if not cinematic:
		_place_radar()
	_show_cinematic_hint(cinematic)
	for id in mode_buttons:
		mode_buttons[id].set_pressed_no_signal(id == mode)


## Tab: Minimal → Standart → Detaylı → Minimal (sinematikten çıkarken sıradaki moda geçer). Seçim saklanır.
func cycle_mode() -> void:
	var current := _mode_before_cinematic if mode == CINEMATIC else mode
	var next: String = HudStyle.MODES[(HudStyle.MODES.find(current) + 1) % HudStyle.MODES.size()]
	choose_mode(next)
	show_message(Texts.t("hud2.mode_changed", [Texts.t("hud2.mode_" + next)]))


func choose_mode(id: String) -> void:
	set_mode(id)
	OptionsService.save_hud_mode(id)


## B: sinematik mod ve önceki moda dönüş.
func toggle_cinematic() -> void:
	set_mode(_mode_before_cinematic if mode == CINEMATIC else CINEMATIC)


func choose_color(id: String) -> void:
	color_id = id
	HudStyle.recolor(root, HudStyle.color_of(id))
	OptionsService.save_hud_color(id)
	for key in color_buttons:
		color_buttons[key].set_pressed_no_signal(key == id)


func choose_scale(percent: int) -> void:
	hud_scale = percent
	OptionsService.save_hud_scale(percent)
	_apply_scale()
	for key in scale_buttons:
		scale_buttons[key].set_pressed_no_signal(key == percent)


func choose_minimap(id: String) -> void:
	minimap = id
	if id != "off":
		_minimap_last = id
	OptionsService.save_hud_minimap(id)
	for key in minimap_buttons:
		minimap_buttons[key].set_pressed_no_signal(key == id)
	_place_radar()


## N: mini haritayı kapatır / son boyuyla açar. Seçim saklanır.
func toggle_minimap() -> void:
	choose_minimap(_minimap_last if minimap == "off" else "off")
	show_message(Texts.t("hud2.minimap_changed", [Texts.t("hud2.minimap_" + minimap)]))


## Hedef görüntüsü penceresi (KURALLAR §66). Sahne her karede `sensor_view` değerini okur. Seçim saklanır.
func choose_sensor(id: String) -> void:
	sensor_view = id
	OptionsService.save_hud_sensor(id)
	for key in sensor_buttons:
		sensor_buttons[key].set_pressed_no_signal(key == id)


## T: sıradaki sensör görüntüsü (Kapalı → Otomatik → Kamera → Termal).
func cycle_sensor() -> void:
	var ids: Array = HudStyle.SENSOR_IDS
	choose_sensor(ids[(ids.find(sensor_view) + 1) % ids.size()])
	show_message(Texts.t("hud2.sensor_changed", [Texts.t("hud2.sensor_" + sensor_view)]))


## Yardımcı çizgiler (KURALLAR §186): "off" | "on". Seçim saklanır; sahne `guides` değerini her karede okur.
func choose_guides(id: String) -> void:
	guides = id == "on"
	OptionsService.save_hud_guides(guides)
	for key in guides_buttons:
		guides_buttons[key].set_pressed_no_signal(key == id)


## G: yardımcı çizgileri açar / kapatır.
func toggle_guides() -> void:
	choose_guides("off" if guides else "on")
	show_message(Texts.t("hud2.guides_changed", [Texts.t("hud2.guides_on" if guides else "hud2.guides_off")]))


func choose_guides_alpha(percent: int) -> void:
	guides_alpha = percent
	OptionsService.save_hud_guides_alpha(percent)
	for key in guides_alpha_buttons:
		guides_alpha_buttons[key].set_pressed_no_signal(key == percent)


## Varsayılana dön: mod, renk, ölçek, mini harita, sensör ekranı ve yardımcı çizgiler ilk değerlerine döner.
func reset_defaults() -> void:
	choose_mode(DEFAULT_MODE)
	choose_color(DEFAULT_COLOR)
	choose_scale(DEFAULT_SCALE)
	choose_minimap(DEFAULT_MINIMAP)
	choose_sensor(HudStyle.DEFAULT_SENSOR_ID)
	choose_guides(HudStyle.DEFAULT_GUIDES_ID)
	choose_guides_alpha(HudStyle.DEFAULT_GUIDE_ALPHA)


## Üst üste binen hedef yazılarından önemli olan kalır; sinematik modda hepsi gizlenir.
func arrange_world_labels(camera: Camera3D, views: Array, focus: Node2D) -> void:
	hidden_labels = WorldLabels.arrange(camera, views, focus, _aircraft.position, mode == CINEMATIC)


## Uygulanan ölçek: seçilen ölçek, ama küçük yazı ekranda okunamayacak kadar küçülmez (§9; 720p'de %75 → ~%104).
func effective_scale() -> float:
	var window_height := maxf(float(get_window().size.y), 1.0)
	var minimum := HudStyle.MIN_TEXT_PIXELS * 1080.0 / (HudStyle.SMALL_SIZE * window_height)
	return maxf(hud_scale / 100.0, minimum)


## Kök, ekranın 1/ölçek boyunda bir alana yerleşip ölçek kadar büyütülür: kenar bağları her ölçekte doğru kalır.
func _apply_scale() -> void:
	var s := effective_scale()
	var target := get_viewport().get_visible_rect().size / s
	if root.size != target or root.scale.x != s:
		root.scale = Vector2(s, s)
		root.position = Vector2.ZERO
		root.size = target
		_place_target_info()
		if _message_panel != null and _message_panel.visible:
			_set_message(_message_label.text)   # bant yeni ölçekte yeniden sığdırılır
	_fit_rows()


## Üst satırlar yön şeridine, kısayol açıklamaları uçuş durumuna değmesin: yer yoksa satır alt alta geçer,
## açıklamalar gizlenir (tuş kutuları kalır).
func _fit_rows() -> void:
	if title_row == null or clock_row == null:
		return
	var half := root.size.x * 0.5
	var edge := float(HudStyle.px(HudStyle.EDGE) + HudStyle.px(ROW_GAP))
	# Minimal modda yön şeridi yoktur; ortada uyarılar ve mesaj bandı durur.
	var side := half - edge - (heading_tape.custom_minimum_size.x if heading_tape.visible else float(HudStyle.px(MODERN_MESSAGE_WIDTH))) * 0.5
	var stacked := _row_width(title_row) > side
	if title_row.vertical != stacked:
		title_row.vertical = stacked
		_title_separator.visible = not stacked
	stacked = _wide(_time_row) + _wide(weather_label) * float(weather_label.visible) + clock_row.get_theme_constant("separation") > side
	if clock_row.vertical != stacked:
		clock_row.vertical = stacked
	stacked = _wide(_time_row) > side
	if _time_row.vertical != stacked:
		_time_row.vertical = stacked
	var room := half - edge - state_row.get_combined_minimum_size().x * 0.5
	var captions: bool = shortcut_row.full_width() <= room
	if shortcut_row.has_captions() != captions:
		shortcut_row.set_captions(captions)


## Satır yan yana dizilirse kaplayacağı genişlik (görünen çocuklar).
static func _row_width(row: BoxContainer) -> float:
	var total := 0.0
	var count := 0
	for child in row.get_children():
		if (child as Control).visible:
			total += _wide(child as Control)
			count += 1
	return total + row.get_theme_constant("separation") * maxi(count - 1, 0)


## Gizli çocuklar da sayılarak yatay en küçük genişlik (ayraç satır alt altayken gizlidir).
static func _wide(control: Control) -> float:
	if control is BoxContainer:
		var total := 0.0
		for child in control.get_children():
			total += (child as Control).get_combined_minimum_size().x
		return total + control.get_theme_constant("separation") * maxi(control.get_child_count() - 1, 0)
	return control.get_combined_minimum_size().x


## Sahnenin HUD'a eklediği çizimler (radar, hedef işareti) sinematik modda görünmez.
func _apply_extras() -> void:
	var alpha := 0.0 if mode == CINEMATIC else 1.0
	for child in get_children():
		if child is CanvasItem and not [root, pause_menu, target_info, controls_help, hangar_panel, instrument_panel,
				cinematic_hint].has(child):
			(child as CanvasItem).modulate.a = alpha


func _show_cinematic_hint(on: bool) -> void:
	if cinematic_hint == null:
		return
	if _hint_tween != null:
		_hint_tween.kill()
	cinematic_hint.visible = on
	cinematic_hint.modulate.a = 1.0
	if on and is_inside_tree():
		_hint_tween = create_tween()
		_hint_tween.tween_interval(HINT_SECONDS)
		_hint_tween.tween_property(cinematic_hint, "modulate:a", 0.0, 0.2)


## Esc menüsündeki HUD bölümü: mod, renk ve ölçek (ses ve görüntü ayarlarının altında).
func _build_hud_settings() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	var rows := [
		["hud2.setting_mode", HudStyle.MODES, mode_buttons, func(id): return Texts.t("hud2.mode_" + id), choose_mode],
		["hud2.setting_color", HudStyle.COLOR_IDS, color_buttons, func(id): return Texts.t("hud2.color_" + id), choose_color],
		["hud2.setting_scale", HudStyle.SCALES, scale_buttons, func(id): return Texts.t("hud2.scale", [id]), choose_scale],
		["hud2.setting_minimap", HudStyle.MINIMAP_IDS, minimap_buttons, func(id): return Texts.t("hud2.minimap_" + id), choose_minimap],
		["hud2.setting_sensor", HudStyle.SENSOR_IDS, sensor_buttons, func(id): return Texts.t("hud2.sensor_" + id), choose_sensor],
		["hud2.setting_guides", HudStyle.GUIDE_IDS, guides_buttons, func(id): return Texts.t("hud2.guides_" + id), choose_guides],
		["hud2.setting_guides_alpha", HudStyle.GUIDE_ALPHAS, guides_alpha_buttons, func(id): return Texts.t("hud2.scale", [id]), choose_guides_alpha],
	]
	for row_data in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
		var caption := Label.new()
		caption.theme_type_variation = "KitMuted"
		caption.text = Texts.t(row_data[0])
		caption.custom_minimum_size.x = UiTokens.px(110)
		row.add_child(caption)
		var group := ButtonGroup.new()
		for id in row_data[1]:
			var button := Button.new()
			button.text = row_data[3].call(id)
			button.toggle_mode = true
			button.button_group = group
			button.theme_type_variation = "KitSecondary"
			button.custom_minimum_size.y = UiTokens.px(UiTokens.BUTTON_HEIGHT)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(row_data[4].bind(id))
			row.add_child(button)
			row_data[2][id] = button
		box.add_child(row)
	for id in color_buttons:
		var tint := HudStyle.color_of(id)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			color_buttons[id].add_theme_color_override(key, tint)
	color_buttons[color_id].set_pressed_no_signal(true)
	scale_buttons[hud_scale].set_pressed_no_signal(true)
	minimap_buttons[minimap].set_pressed_no_signal(true)
	sensor_buttons[sensor_view].set_pressed_no_signal(true)
	guides_buttons["on" if guides else "off"].set_pressed_no_signal(true)
	guides_alpha_buttons[guides_alpha].set_pressed_no_signal(true)
	reset_button = Button.new()
	reset_button.text = Texts.t("hud2.reset")
	reset_button.theme_type_variation = "KitSecondary"
	reset_button.custom_minimum_size.y = UiTokens.px(UiTokens.BUTTON_HEIGHT)
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset_button.pressed.connect(reset_defaults)
	box.add_child(reset_button)
	pause_menu.add_setting(Texts.t("hud2.settings"), box)
	_hud_settings_box = box.get_parent()


func _keep_hud_settings_last() -> void:
	if _hud_settings_box != null:
		_hud_settings_box.get_parent().move_child(_hud_settings_box, -1)


# --- Güncelleme --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	if _clock == null or instrument_panel == null:
		return
	_apply_scale()
	if mode == CINEMATIC:
		_apply_extras()
		return
	var total := int(_clock.elapsed)
	var limit := int(_controller.get_time_limit())
	_time_label.text = Texts.t("hud2.time", [total / 60, total % 60, limit / 60, limit % 60]) if limit > 0 \
		else Texts.t("hud2.time_open", [total / 60, total % 60])
	var progress: Vector2i = _controller.get_objective_progress()
	_objectives_label.text = ("%s %d/%d" % [Texts.t("route.stops"), progress.x, progress.y]) if _controller.route != null else Texts.t("hud2.detections" if _controller.is_recon() else "hud2.objectives", [progress.x, progress.y])
	speed_tape.set_value(instrument_panel.speed_kmh)
	altitude_tape.set_value(instrument_panel.altitude, UiFormat.group_digits(int(round(instrument_panel.altitude / 10.0)) * 10))
	heading_tape.set_heading(instrument_panel.heading_deg)
	_refresh_status()
	_refresh_warnings()
	_place_radar()


func _refresh_status() -> void:
	aircraft_name_label.text = str(_aircraft.display_name)
	var disabled: bool = _aircraft.is_disabled
	hull_bar.fill_color = HudStyle.CRITICAL if disabled else HudStyle.NORMAL
	hull_bar.set_values(_aircraft.hp, _aircraft.max_hp, "%d%%" % _percent(_aircraft.hp, _aircraft.max_hp))
	energy_bar.fill_color = HudStyle.CRITICAL if instrument_panel.energy_warning else HudStyle.NORMAL
	energy_bar.set_values(_aircraft.energy, _aircraft.max_energy, "%d%%" % _percent(_aircraft.energy, _aircraft.max_energy))
	flight_state_label.text = HudStyle.upper(instrument_panel.get_value_text("state"))
	flight_state_label.add_theme_color_override("font_color", HudStyle.CRITICAL if disabled else HudStyle.NORMAL)
	if details_box.visible:
		for key in _detail_values:
			_detail_values[key].text = instrument_panel.get_value_text(key)


static func _percent(current: float, maximum: float) -> int:
	return int(round(current / maximum * 100.0)) if maximum > 0.0 else 0


## Kritik uyarılar durum sürdükçe kalır (kilitlenme > arazi > tehdit > enerji); metin ve ikonla.
func _refresh_warnings() -> void:
	_show_chip("lock", instrument_panel.lock_warning, Texts.t("hud2.warn_lock", [instrument_panel.lock_seconds]))
	var altitude_system: RefCounted = instrument_panel.altitude_system
	_show_chip("terrain", altitude_system != null and altitude_system.terrain_warning, Texts.t("hud2.warn_terrain"))
	_show_chip("threat", instrument_panel.threat_warning and not instrument_panel.lock_warning, Texts.t("hud2.warn_threat"))
	_show_alert(instrument_panel.energy_warning)


## Uyarı etiketi yalnız metni değişince yeniden kurulur; dünyanın üzerinde okunması için koyu zemin ve kontur alır.
func _show_chip(key: String, on: bool, text: String) -> void:
	var chip: PanelContainer = _warning_chips[key]
	chip.visible = on
	if not on or chip.get_text() == text:
		return
	chip.setup(chip.kind, text, "danger" if key == "lock" else "warning")
	var box := chip.get_theme_stylebox("panel") as StyleBoxFlat
	box.bg_color = Color(HudStyle.SURFACE, 0.78)
	box.border_color = Color(chip.get_color(), 0.9)
	var label: Label = chip._label
	label.add_theme_color_override("font_outline_color", HudStyle.OUTLINE)
	label.add_theme_constant_override("outline_size", maxi(2, HudStyle.px(4)))


## Mini harita: sahnenin radar ekranı her kamera görünümünde sol altta durur (Standart ve Detaylı modda, açıksa).
## Uçak durumu (ad, gövde, enerji) mini haritanın altında, onunla aynı genişliktedir; mini harita hız şeridi ile
## durum kutusu arasına sığmazsa küçülür. En küçük boyda bile sığmıyorsa (büyük ölçek, Detaylı mod) durum kutusu
## mini haritanın sağına geçer.
func _place_radar() -> void:
	if _radar == null:
		for child in get_children():
			if child.get_script() == RadarScope:
				_radar = child
		if _radar == null:
			return
	_radar.visible = minimap != "off" and (mode == "standard" or mode == "detailed")
	var s := effective_scale()
	var edge := HudStyle.px(HudStyle.EDGE) * s
	var width := float(HudStyle.px(STATUS_WIDTH_COMPACT))
	var margin := float(HudStyle.px(HudStyle.EDGE))
	if _radar.visible:
		var screen := get_viewport().get_visible_rect().size
		var tape_bottom := (speed_tape.get_global_transform() * Vector2(0.0, speed_tape.size.y)).y
		var below := status_box.size.y * s + HudStyle.px(8) * s   # durum kutusu ve arasındaki boşluk
		var room := screen.y - edge - tape_bottom - HudStyle.px(12) * s - below
		if (room - 8.0) / 2.0 < MINIMAP_MIN_RADIUS:
			room += below
			below = 0.0
		var radius := minf(float(HudStyle.MINIMAP_RADIUS[minimap]), (room - 8.0) / 2.0)
		_radar.radius = maxf(radius, MINIMAP_MIN_RADIUS)
		var side: float = _radar.radius * 2.0 + 8.0
		_radar.offset_left = edge
		_radar.offset_right = edge + side
		_radar.offset_bottom = -edge - below
		_radar.offset_top = -edge - below - side
		if below > 0.0:
			width = maxf(width, side / s)
		else:
			margin = (_radar.offset_right + HudStyle.px(12) * s) / s
	_status_margin.add_theme_constant_override("margin_left", int(margin))
	if not is_equal_approx(status_box.custom_minimum_size.x, width):
		status_box.custom_minimum_size.x = width
		status_box.size.x = width   # mini harita küçülünce kutu da daralır


# --- Klavye ve Esc menüsü ----------------------------------------------------------------------------------------

## Esc: önce açık panel kapanır (yardım, hangar, hedef bilgisi; eski sıra); yoksa menü açılır ve oyun durur.
## Zorunlu yedek uçak seçimi açıkken ve görev bittikten sonra menü açılmaz. Tab / B / N / T menü kapalıyken çalışır.
func _unhandled_input(event: InputEvent) -> void:
	for action in [&"hud_cycle_mode", &"hud_toggle_visibility", &"hud_toggle_minimap", &"hud_cycle_sensor"]:
		if event.is_action_pressed(action):
			if pause_menu.visible:
				return
			get_viewport().set_input_as_handled()
			match action:
				&"hud_cycle_mode": cycle_mode()
				&"hud_toggle_visibility": toggle_cinematic()
				&"hud_cycle_sensor": cycle_sensor()
				_: toggle_minimap()
			return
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
	pause_menu.set_save_blocked(Texts.t("save.blocked_down") if _aircraft.is_disabled else "")
	pause_menu.open()


func _on_menu_closed() -> void:
	_clock.set_speed(_speed_before_menu)
