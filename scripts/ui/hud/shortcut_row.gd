extends HBoxContainer
## Kısayol satırı (HUD 2.0, KURALLAR §184): sağ altta tuş kutusu ve açıklaması (Harita, Üsse Dön, Menü). Öğeler
## tıklanabilir; tuş adı gerçek atamadan okunur. Yer daralınca açıklamalar gizlenir, tuş kutuları kalır.
## Yalnızca çağırır: her öğe kendisine verilen işlevi çalıştırır, oyun durumuna dokunmaz.

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")

var items := {}          # kimlik -> Button
var _captions: Array[Label] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", HudStyle.px(14))


## action: InputMap eylemi (tuş adı buradan okunur); caption: açıklama; run: tıklanınca çağrılır.
func add_item(id: String, action: StringName, caption: String, run: Callable) -> void:
	if items.has(id):
		return
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", HudStyle.px(8))
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(row)
	row.add_child(key_cap(action))
	var text := HudStyle.title(caption, HudStyle.SMALL_SIZE, HudStyle.SECONDARY)
	row.add_child(text)
	_captions.append(text)
	button.mouse_entered.connect(func(): text.add_theme_color_override("font_color", HudStyle.primary))
	button.mouse_exited.connect(func(): text.add_theme_color_override("font_color", HudStyle.SECONDARY))
	button.pressed.connect(run)
	row.minimum_size_changed.connect(func(): button.custom_minimum_size = row.get_combined_minimum_size())
	button.custom_minimum_size = row.get_combined_minimum_size()
	add_child(button)
	items[id] = button


## Tuş kutusu: ince çerçeve içinde eyleme atanmış tuşun adı.
static func key_cap(action: StringName) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := HudStyle.panel_box(0.45)
	box.border_color = Color(HudStyle.SECONDARY, 0.7)
	box.set_corner_radius_all(HudStyle.px(4))
	cap.add_theme_stylebox_override("panel", box)
	cap.add_child(HudStyle.label(key_name(action), HudStyle.SMALL_SIZE, HudStyle.SECONDARY))
	return cap


## Açıklamalar açık/kapalı (yer daralınca kapanır; tuş kutuları kalır).
func set_captions(on: bool) -> void:
	for text in _captions:
		text.visible = on


func has_captions() -> bool:
	return _captions.is_empty() or _captions[0].visible


## Açıklamalar açıkken satırın genişliği (yer hesabı için).
func full_width() -> float:
	var total := 0.0
	for id in items:
		var row: HBoxContainer = items[id].get_child(0)
		var width := float(row.get_theme_constant("separation")) * (row.get_child_count() - 1)
		for child in row.get_children():
			width += (child as Control).get_combined_minimum_size().x
		total += width
	return total + get_theme_constant("separation") * maxi(items.size() - 1, 0)


## Eyleme atanmış ilk tuşun adı (ör. "J", "Esc"); atama yoksa eylem adı.
static func key_name(action: StringName) -> String:
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
				var text := OS.get_keycode_string(code)
				return "Esc" if text == "Escape" else text
	return str(action)
