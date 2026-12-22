extends PanelContainer
## Sağda, tıklanan nesnenin bilgisi (GDD §3 görev ekranı). Oyun durumunu değiştirmez; "Ateş et" düğmesi yalnız
## `attack_pressed` sinyali yollar (atışı görev sahnesi başlatır).

signal attack_pressed

const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const BOTTOM_GAP := 64.0   # alt şerit (araç kartı ve mühimmat düğmeleri) yüksekliği + boşluk

var _aircraft: Node2D
var _catalog: RefCounted
var _target: Node2D = null
## 3D görevde CombatSystem: menzil satırı atış kuralının kendisinden okunur (kamera menzili, görüş hattı; §76).
var combat: RefCounted = null
var _label: Label
var attack_button: Button   # seçili hedefe ateş: küçük işarete sağ tıklamak gerekmesin


func setup(aircraft: Node2D, catalog: RefCounted) -> void:
	_aircraft = aircraft
	_catalog = catalog
	# Sağ alt köşe, alt şeridin üstü: içeriden görünümün hız/yükseklik kutularını ve sağ üst paneli örtmez.
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_right = -8.0
	offset_bottom = -BOTTOM_GAP
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	add_child(column)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	column.add_child(_label)
	attack_button = Button.new()
	attack_button.text = Texts.t("info.attack_button")
	attack_button.focus_mode = Control.FOCUS_NONE   # boşluk tuşu duraklatmada kalsın
	attack_button.pressed.connect(func(): attack_pressed.emit())
	column.add_child(attack_button)
	visible = false


## HUD görünümü (KURALLAR §145): HUD'un yazı tipi, ölçüsü ve zemini. scale: HUD ölçeği.
func apply_hud_style(ui_theme: Theme, box: StyleBox, font_size: int, color: Color) -> void:
	theme = ui_theme
	add_theme_stylebox_override("panel", box)
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", color)


## null verilirse panel kapanır.
func show_target(target: Node2D) -> void:
	_target = target
	visible = target != null
	refresh()


func get_text() -> String:
	return _label.text


func _process(_delta: float) -> void:
	if visible:
		refresh()


func refresh() -> void:
	if _target == null:
		return
	attack_button.visible = not _target.is_disabled and _aircraft.selected_munition_id != "" and not _aircraft.is_disabled
	var distance: float = _aircraft.position.distance_to(_target.position)
	var lines := PackedStringArray([
		_target.display_name,
		Texts.t("info.hp", [_target.hp, _target.max_hp]),
		Texts.t("info.state", [Texts.t("damage." + _target.state_id)]),
		Texts.t("info.distance", [UiFormat.distance(distance)]),
	])
	var munition_id: String = _aircraft.selected_munition_id
	if munition_id == "":
		lines.append(Texts.t("info.no_munition"))
	else:
		var munition: Dictionary = _catalog.get_munition(munition_id)
		var key := "info.in_range"
		if distance > float(munition["game_stats"]["range"]) * _aircraft.range_factor:
			key = "info.out_of_range"
		elif distance < float(munition["game_stats"]["min_range"]):
			key = "info.too_close"
		if combat != null:
			var reason: String = combat.range_reason(_aircraft, _target)
			key = "info.in_range" if reason == "" else "info." + reason
		lines.append(Texts.t(key, [munition["display_name"]]))
	var protection: Variant = _target.get("protection")   # dağ deposu (KURALLAR §92)
	if protection is Dictionary and not protection.is_empty():
		lines.append(Texts.t("info.protection", [int(protection["armor"]), int(protection["hit_penalty"])]))
	if "fire_interval" in _target:   # hava savunması
		lines.append(Texts.t("info.defense", [UiFormat.distance(_target.weapon_range), int(_target.ceiling_m), int(_target.hit_chance),
			_target.damage_to_aircraft]))
		lines.append(Texts.t("info.sensor_" + _target.sensor))
		if _target.sensor_damage > 0:
			lines.append(Texts.t("info.part_sensor", [UiFormat.distance(_target.weapon_range), UiFormat.distance(_target.get_base_range())]))
		if _target.launcher_damage > 0:
			lines.append(Texts.t("info.part_launcher", [_target.fire_interval, _target.get_base_interval()]))
	var aboard: Variant = _target.get("onboard_defenses")   # gemideki savunmalar (KURALLAR §67, §170)
	for onboard: Node2D in (aboard if aboard != null else []):
		if onboard.is_disabled:
			lines.append(Texts.t("info.onboard_silent"))
		else:
			lines.append(Texts.t("info.onboard", [Texts.t("info.defense", [UiFormat.distance(onboard.weapon_range), int(onboard.ceiling_m),
				int(onboard.hit_chance), onboard.damage_to_aircraft])]))
	_label.text = "\n".join(lines)
	# Sağ alt köşe sabit kalır; satır sayısı azalınca panel de küçülür.
	var fit := get_combined_minimum_size()
	offset_left = offset_right - fit.x
	offset_top = offset_bottom - fit.y
