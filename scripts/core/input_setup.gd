extends RefCounted
## Giriş eylemlerini (InputMap) kodla tanımlar. Oyun kodu tuş yerine eylem adını kullanır.

static func register_actions() -> void:
	_add_key_action(&"pan_left", [KEY_A, KEY_LEFT])
	_add_key_action(&"pan_right", [KEY_D, KEY_RIGHT])
	_add_key_action(&"pan_up", [KEY_W, KEY_UP])
	_add_key_action(&"pan_down", [KEY_S, KEY_DOWN])
	_add_key_action(&"zoom_in", [KEY_EQUAL])
	_add_key_action(&"zoom_out", [KEY_MINUS])
	_add_mouse_action(&"zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_add_mouse_action(&"zoom_out", MOUSE_BUTTON_WHEEL_DOWN)
	_add_mouse_action(&"select", MOUSE_BUTTON_LEFT)
	_add_mouse_action(&"move_command", MOUSE_BUTTON_RIGHT)
	_add_key_action(&"pause_toggle", [KEY_SPACE])
	_add_key_action(&"mute_toggle", [KEY_M])
	_add_key_action(&"fullscreen_toggle", [KEY_F11])
	_add_key_action(&"help_toggle", [KEY_H])
	_add_key_action(&"speed_1", [KEY_1])
	_add_key_action(&"speed_2", [KEY_2])
	_add_key_action(&"speed_3", [KEY_3])
	# Yükseklik, kamera ve savunma örtüsü
	_add_key_action(&"altitude_down", [KEY_Q])
	_add_key_action(&"altitude_up", [KEY_E])
	_add_key_action(&"camera_toggle", [KEY_V])
	_add_key_action(&"camera_reset", [KEY_F])
	_add_key_action(&"sensor_overlay_toggle", [KEY_G])
	_add_key_action(&"coverage_toggle", [KEY_C])
	_add_key_action(&"tactical_map", [KEY_J])
	_add_key_action(&"return_home", [KEY_U])
	_add_key_action(&"attack_selected", [KEY_R])   # bilgi panelinde seçili hedefe ateş
	# Yeni HUD (UI-07): mod değiştir, HUD gizle/göster (sinematik)
	_add_key_action(&"hud_cycle_mode", [KEY_TAB])
	_add_key_action(&"hud_toggle_visibility", [KEY_B])
	_add_key_action(&"hud_toggle_minimap", [KEY_N])
	_add_key_action(&"hud_cycle_sensor", [KEY_T])


static func _ensure_action(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


static func _add_key_action(action: StringName, keys: Array) -> void:
	_ensure_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)


static func _add_mouse_action(action: StringName, button: MouseButton) -> void:
	_ensure_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)
