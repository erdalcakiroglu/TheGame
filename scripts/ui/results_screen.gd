extends Control
## Görev sonuç ekranı: başarı/başarısızlık, süre, kalan can, kullanılan ekipman ve puan.
## Tekrar dene, hazırlığa dön ve ana menü seçenekleri sunar. Oyun durumunu değiştirmez.

const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CommandBackground := preload("res://scripts/ui/command_background.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")

## SceneFlow doldurur: sonuç sözlüğü ve görevin başlangıç bilgisi (catalog, loadout, weather_id).
var result: Dictionary = {}
var catalog: RefCounted = null
var loadout: Dictionary = {}
var weather_id := ""


func _ready() -> void:
	UiTheme.apply()
	add_child(CommandBackground.new())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.custom_minimum_size = Vector2(500, 0)
	var frame := PanelContainer.new()
	center.add_child(frame)
	var padding := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, 20)
	frame.add_child(padding)
	padding.add_child(column)
	var success: bool = result["success"]
	var title := Label.new()
	title.text = Texts.t("result.success" if success else "result.failed")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.5, 1.0, 0.55) if success else Color(1.0, 0.45, 0.4))
	column.add_child(title)
	var mission_id := str(result.get("mission_id", ""))
	if mission_id != "":
		var heading := str(catalog.get_mission(mission_id)["display_name"])
		var difficulty: Dictionary = catalog.get_difficulty(str(result.get("difficulty_id", "")))
		if not difficulty.is_empty():
			heading = Texts.t("result.mission_difficulty", [heading, difficulty["display_name"]])
		_add_line(column, heading)
	_add_line(column, Texts.t("result.reason." + str(result["reason"])))
	var total := int(result["elapsed"])
	# Süre, can ve enerji tek satır: kayıp listesi uzasa da panel ekrana sığar.
	_add_line(column, " · ".join([Texts.t("result.time", [total / 60, total % 60]),
		Texts.t("result.hp", [result["aircraft_hp"], result["aircraft_max_hp"]]), Texts.t("result.energy", [result["energy_left"]])]))
	var targets_key := "result.detections" if result.get("objective", "strike") == "recon" else "result.targets"
	_add_line(column, Texts.t(targets_key, [result["targets_down"], result["targets_total"]]))
	# Tek satır: beş mühimmat türünde de ekrana sığar.
	var used: Dictionary = result["munitions_used"]
	var parts := PackedStringArray()
	for munition_id in used:
		var name: String = catalog.get_munition(str(munition_id))["display_name"]
		parts.append(Texts.t("result.munition_row", [name, used[munition_id]]))
	_add_line(column, "%s %s" % [Texts.t("result.munitions"),
		Texts.t("result.none_used") if parts.is_empty() else ", ".join(parts)])
	var fleet: Dictionary = result.get("fleet", {})
	if not fleet.is_empty():
		_add_fleet_lines(column, fleet)
	var score := Label.new()
	score.text = Texts.t("result.score", [result["score"]])
	score.add_theme_font_size_override("font_size", 28)
	score.theme_type_variation = &"HeaderLabel"
	column.add_child(score)
	var seed_line := _add_line(column, Texts.t("result.seed", [result["seed"]]))
	seed_line.add_theme_font_size_override("font_size", 13)
	seed_line.add_theme_color_override("font_color", UiTheme.TEXT_DISABLED)
	var aircraft_uid := str(result.get("aircraft_uid", ""))
	var difficulty_id := str(result.get("difficulty_id", ""))
	var to_base := Button.new()
	to_base.text = Texts.t("result.to_base")
	to_base.theme_type_variation = &"PrimaryButton"
	to_base.pressed.connect(func(): SceneFlow.go_to_base(get_tree(), catalog))
	column.add_child(to_base)
	var retry := Button.new()
	retry.text = Texts.t("result.retry")
	retry.pressed.connect(func(): SceneFlow.start_mission(get_tree(), catalog, loadout, weather_id, mission_id, aircraft_uid, difficulty_id))
	column.add_child(retry)
	# Tamirdeki veya kaybedilen uçakla tekrar uçulamaz; aynı yükleme için kredi de yetmelidir.
	var unavailable: bool = fleet.get("status", "ok") != "ok"
	var short_of_credits: bool = not fleet.is_empty() and LoadoutRules.credit_cost(loadout, catalog) > int(fleet["credits"])
	retry.disabled = unavailable or short_of_credits
	# Kapalı düğmelerin nedeni yazılır; oyuncu neden tekrar deneyemediğini bilir.
	var blocked := ""
	if unavailable:
		blocked = Texts.t("result.retry_blocked_" + str(fleet["status"]), [fleet["name"]])
	elif short_of_credits:
		blocked = Texts.t("result.retry_blocked_credits")
	if blocked != "":
		var hint := _add_line(column, blocked)
		hint.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
		column.move_child(hint, retry.get_index())
	var to_prep := Button.new()
	to_prep.text = Texts.t("result.to_prep")
	to_prep.pressed.connect(func(): SceneFlow.go_to_preparation(get_tree(), catalog, mission_id, aircraft_uid, difficulty_id))
	column.add_child(to_prep)
	to_prep.disabled = unavailable
	var to_menu := Button.new()
	to_menu.text = Texts.t("result.to_menu")
	to_menu.pressed.connect(func(): SceneFlow.go_to_menu(get_tree()))
	column.add_child(to_menu)
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	sfx.play("success" if success else "failure")


func _add_fleet_lines(parent: Control, fleet: Dictionary) -> void:
	var text: String
	match str(fleet["status"]):
		"lost":
			text = Texts.t("result.fleet_lost", [fleet["name"]])
		"damaged":
			text = Texts.t("result.fleet_damaged", [fleet["name"], fleet["repair_days"]])
		_:
			text = Texts.t("result.fleet_ok", [fleet["name"]])
	_add_line(parent, text)
	for other in fleet.get("others", []):
		_add_line(parent, Texts.t("result.fleet_lost", [other["name"]]) if other["status"] == "lost"
			else Texts.t("result.fleet_damaged", [other["name"], other["repair_days"]]))
	if int(fleet["delivery_days"]) > 0:
		_add_line(parent, Texts.t("result.fleet_delivery", [fleet["delivery_days"]]))
	elif fleet["status"] == "lost":
		_add_line(parent, Texts.t("result.fleet_order_hint"))
	_add_line(parent, Texts.t("result.credits", [fleet["reward"], fleet["ammo_cost"], fleet["repair_cost"], fleet["credits"]]))


func _add_line(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # uzun satır sütunu genişletmez
	parent.add_child(label)
	return label
