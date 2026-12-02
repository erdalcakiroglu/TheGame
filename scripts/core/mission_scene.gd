extends Node2D
## Görev sahnesinin kökü: katalogları yükler; başarısızsa hatayı ekranda gösterir,
## başarılıysa harita, araç, kamera ve komut denetleyicisini kurar.

const InputSetup := preload("res://scripts/core/input_setup.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")

@onready var _map_view: Node2D = $MapView
@onready var _aircraft: Node2D = $Aircraft
@onready var _camera: Camera2D = $Camera
@onready var _command_controller: Node = $CommandController


func _ready() -> void:
	InputSetup.register_actions()
	var catalog := CatalogLoader.new()
	if not catalog.load_all():
		_show_errors(catalog.errors)
		return
	var settings := catalog.settings
	var map_data := catalog.get_map(str(settings["start_map_id"]))
	var aircraft_data := catalog.get_aircraft(str(settings["start_aircraft_id"]))
	var world_size := Vector2(map_data["world_size"][0], map_data["world_size"][1])
	var spawn: Array = map_data["spawn_points"][0]["position"]
	_map_view.setup(map_data)
	_aircraft.setup(aircraft_data, Vector2(spawn[0], spawn[1]), world_size)
	_camera.setup(world_size, settings["input_settings"])
	_command_controller.setup(_aircraft, _camera, settings["input_settings"])


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	_aircraft.visible = false
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)
