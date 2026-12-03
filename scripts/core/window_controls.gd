extends Node
## Pencere kısayolu: F11 tam ekrana geçer, tekrar basınca önceki pencere haline döner.
## Ana menü bir kez köke ekler; ekranlar değişse de kalır.

const InputSetup := preload("res://scripts/core/input_setup.gd")
const NODE_NAME := "WindowControls"

static var _instance: Node = null

var _previous_mode := DisplayServer.WINDOW_MODE_WINDOWED


static func ensure(tree: SceneTree) -> void:
	if is_instance_valid(_instance):   # ekleme kare sonunda olduğu için ağaca bakmak yetmez
		return
	var node: Node = load("res://scripts/core/window_controls.gd").new()
	node.name = NODE_NAME
	_instance = node
	tree.root.add_child.call_deferred(node)


func _ready() -> void:
	InputSetup.register_actions()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fullscreen_toggle"):
		toggle_fullscreen()


func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(_previous_mode)
	else:
		_previous_mode = mode
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
