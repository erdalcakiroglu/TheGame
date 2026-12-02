extends Node2D
## Görev sahnesinin kökü: ayarları ve haritayı JSON'dan okur, harita ve kamerayı kurar.

const InputSetup := preload("res://scripts/core/input_setup.gd")
const JsonLoader := preload("res://scripts/data/json_loader.gd")
const SETTINGS_PATH := "res://data/game_settings.json"
const MAPS_PATH := "res://data/maps.json"

@onready var _map_view: Node2D = $MapView
@onready var _camera: Camera2D = $Camera


func _ready() -> void:
	InputSetup.register_actions()
	var settings := JsonLoader.load_dict(SETTINGS_PATH)
	var maps := JsonLoader.load_dict(MAPS_PATH)
	if settings.is_empty() or maps.is_empty():
		return
	var map_data := _find_map(maps, str(settings.get("start_map_id", "")))
	if map_data.is_empty():
		push_error("Harita bulunamadı: start_map_id='%s'" % settings.get("start_map_id", ""))
		return
	_map_view.setup(map_data)
	_camera.setup(Vector2(map_data["world_size"][0], map_data["world_size"][1]), settings["input_settings"])


func _find_map(maps: Dictionary, map_id: String) -> Dictionary:
	for m in maps.get("maps", []):
		if m.get("id", "") == map_id:
			return m
	return {}
