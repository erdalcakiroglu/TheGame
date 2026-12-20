extends AcceptDialog
## Bilgi kartı: bir uçağın veya mühimmatın oyun değerleri ile ansiklopedik teknik bilgisi.
## AcceptDialog, Godot'nun tek "Kapat" düğmeli hazır açılır penceresidir. Yalnızca okur; oyun durumunu değiştirmez.
## Oyun değerleri teknik bilgilerden türetilmez (GDD §2).

const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")

var _body: Label


func _init() -> void:
	ok_button_text = Texts.t("info_card.close")
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(640, 0)
	add_child(_body)


func show_aircraft(data: Dictionary) -> void:
	var stats: Dictionary = data["game_stats"]
	var sensors: Dictionary = data["sensors"]
	var game := Texts.t("info_card.aircraft_stats", [int(stats["hp"]), roundi(float(stats["move_speed"]) * float(data.get("instrument_display", {}).get("speed_scale", 1.0))),
		roundi(float(stats["energy"]) / float(stats["energy_per_second"]) / 60.0),
		int(stats["equipment_slots"]), UiFormat.reference_distance(float(sensors["camera_range"])), int(data["price"])])
	if float(stats["radar_signature"]) < 1.0:
		game += "\n" + Texts.t("info_card.signature", [roundi(float(stats["radar_signature"]) * 100.0)])
	_open(data, game)


func show_munition(data: Dictionary) -> void:
	var stats: Dictionary = data["game_stats"]
	_open(data, Texts.t("info_card.munition_stats", [int(stats["damage"]), int(stats["base_hit_chance"]),
		UiFormat.reference_distance(float(stats["range"])), int(stats["capacity_cost"]), int(stats["credit_cost"])]))


func get_body_text() -> String:
	return _body.text


func _open(data: Dictionary, game_line: String) -> void:
	var card: Dictionary = data["info_card"]
	title = str(data["display_name"])
	var lines := PackedStringArray([str(card["summary"]), "", Texts.t("info_card.game"), game_line, "", Texts.t("info_card.real")])
	for row in card["rows"]:
		lines.append("%s: %s" % [row[0], row[1]])
	lines.append("")
	lines.append(Texts.t("info_card.note"))
	_body.text = "\n".join(lines)
	reset_size()
	popup_centered()
