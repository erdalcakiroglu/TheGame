extends Control
## Büyük harita ve "Üsse Dön" (KURALLAR §130): harita J ile açılır, tıklanan yer rota olur; U üsse döndürür.
## Yalnız okur ve sinyal verir; uçağa komutu görev sahnesi gönderir. Keşfedilmemiş hedef gösterilmez (§23).

signal destination_chosen(point: Vector2)
signal return_requested

const Texts := preload("res://scripts/core/texts.gd")

const GRID := 384                 # arazi resminin yatay örnek sayısı
const PANEL_SHARE := 0.86         # haritanın ekranda kaplayabileceği pay
const SEA := Color("17506b")
const LOW := Color("9c8a55")
const HIGH := Color("e7ddc4")
const PEAK := 200.0               # en açık tonun yüksekliği (oyun birimi)
const TARGET_COLOR := Color(1.0, 0.82, 0.2)
const DEFENSE_COLOR := Color(1.0, 0.32, 0.25)
const OWN_COLOR := Color(0.4, 1.0, 0.55)

var panel := Control.new()        # haritanın kendisi (testler buradan tıklar)
var buttons := HBoxContainer.new()

var _world := Vector2.ONE
var _aircraft: Node2D
var _objects: Array = []
var _defenses: Array = []
var _sight: RefCounted
var _picture: ImageTexture


func setup(terrain: Object, world: Vector2, aircraft: Node2D, objects: Array, defenses: Array, sight: RefCounted) -> void:
	_world = world
	_aircraft = aircraft
	_objects = objects
	_defenses = defenses
	_sight = sight
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture = _draw_land(terrain)
	buttons.position = Vector2(20, 72)
	add_child(buttons)
	for entry in [["map.open", toggle], ["map.return", func(): return_requested.emit()]]:
		var button := Button.new()
		button.text = Texts.t(entry[0])
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(entry[1])
		buttons.add_child(button)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = true   # büyük menzil daireleri çerçeveden taşmasın
	panel.visible = false
	panel.gui_input.connect(_panel_input)
	panel.draw.connect(_draw_map)
	add_child(panel)


func toggle() -> void:
	panel.visible = not panel.visible
	_fit()


func _fit() -> void:
	var room := get_viewport_rect().size * PANEL_SHARE
	var scale_to := minf(room.x / _world.x, room.y / _world.y)
	panel.size = _world * scale_to
	panel.position = (get_viewport_rect().size - panel.size) / 2.0


func to_panel(point: Vector2) -> Vector2:
	return point / _world * panel.size


func to_world(at: Vector2) -> Vector2:
	return (at / panel.size * _world).clamp(Vector2.ZERO, _world - Vector2.ONE)


func choose(at: Vector2) -> void:
	destination_chosen.emit(to_world(at))
	panel.visible = false


func _panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		choose(event.position)
		panel.accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"tactical_map") or (panel.visible and event.is_action_pressed(&"ui_cancel")):
		toggle()
	elif event.is_action_pressed(&"return_home"):
		return_requested.emit()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if panel.visible:
		_fit()
		panel.queue_redraw()


func _draw_land(terrain: Object) -> ImageTexture:
	var rows := maxi(1, int(GRID * _world.y / _world.x))
	var image := Image.create_empty(GRID, rows, false, Image.FORMAT_RGB8)
	for x in GRID:
		for y in rows:
			var height: float = terrain.get_surface(Vector2((x + 0.5) / GRID, (y + 0.5) / rows) * _world)
			image.set_pixel(x, y, SEA if height <= 0.05 else LOW.lerp(HIGH, clampf(height / PEAK, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


func _draw_map() -> void:
	panel.draw_texture_rect(_picture, Rect2(Vector2.ZERO, panel.size), false)
	panel.draw_rect(Rect2(Vector2.ZERO, panel.size), OWN_COLOR, false, 2.0)
	var unit := panel.size.x / _world.x
	for defense in _defenses:
		if defense.visible and not defense.is_disabled and not defense.is_dormant and not defense.is_onboard():
			var at := to_panel(defense.position)
			panel.draw_arc(at, _sight.effective_range(defense, defense.weapon_range) * unit, 0.0, TAU, 72,
				Color(DEFENSE_COLOR, 0.8), 1.5, true)
			panel.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), DEFENSE_COLOR)
	for object in _objects:
		if object.visible and not object.is_disabled and not _defenses.has(object):
			panel.draw_circle(to_panel(object.position), 3.0, TARGET_COLOR)
	var home := to_panel(_aircraft.get_base_position())
	panel.draw_rect(Rect2(home - Vector2(6, 6), Vector2(12, 12)), OWN_COLOR, false, 2.0)
	var plane := to_panel(_aircraft.position)
	var nose: Vector2 = _aircraft.get_forward()
	panel.draw_colored_polygon(PackedVector2Array([plane + nose * 10.0, plane - nose * 6.0 + nose.orthogonal() * 6.0,
		plane - nose * 6.0 - nose.orthogonal() * 6.0]), Color.WHITE)
	var font := panel.get_theme_default_font()
	panel.draw_string(font, Vector2(10, 20), Texts.t("map.hint"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
