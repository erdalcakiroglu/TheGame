extends Node2D
## Görev sahnesinin kökü: ayarları, haritayı ve aracı JSON'dan okur; harita, araç, kamera ve komut denetleyicisini kurar.

const InputSetup := preload("res://scripts/core/input_setup.gd")
const JsonLoader := preload("res://scripts/data/json_loader.gd")
const SETTINGS_PATH := "res://data/game_settings.json"
const MAPS_PATH := "res://data/maps.json"
const AIRCRAFT_PATH := "res://data/aircraft.json"

@onready var _map_view: Node2D = $MapView
@onready var _aircraft: Node2D = $Aircraft
@onready var _camera: Camera2D = $Camera
@onready var _command_controller: Node = $CommandController


func _ready() -> void:
	InputSetup.register_actions()
	var settings := JsonLoader.load_dict(SETTINGS_PATH)
	var maps := JsonLoader.load_dict(MAPS_PATH)
	var aircraft_catalog := JsonLoader.load_dict(AIRCRAFT_PATH)
	if settings.is_empty() or maps.is_empty() or aircraft_catalog.is_empty():
		return
	var map_id := str(settings.get("start_map_id", ""))
	var map_data := _find_by_id(maps.get("maps", []), map_id)
	if map_data.is_empty():
		push_error("Harita bulunamadı: start_map_id='%s'" % map_id)
		return
	var aircraft_id := str(settings.get("start_aircraft_id", ""))
	var aircraft_data := _find_by_id(aircraft_catalog.get("aircraft", []), aircraft_id)
	if aircraft_data.is_empty():
		push_error("Araç bulunamadı: start_aircraft_id='%s'" % aircraft_id)
		return
	var world_size := Vector2(map_data["world_size"][0], map_data["world_size"][1])
	var spawn: Array = map_data["spawn_points"][0]["position"]
	_map_view.setup(map_data)
	_aircraft.setup(aircraft_data, Vector2(spawn[0], spawn[1]), world_size)
	_camera.setup(world_size, settings["input_settings"])
	_command_controller.setup(_aircraft, _camera, settings["input_settings"])


func _find_by_id(items: Array, item_id: String) -> Dictionary:
	for item in items:
		if item.get("id", "") == item_id:
			return item
	return {}
