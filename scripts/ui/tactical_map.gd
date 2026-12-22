extends Control
## Büyük harita ve "Üsse Dön" (KURALLAR §130): harita J ile açılır, tıklanan yer rota olur; U üsse döndürür.
## Yalnız okur ve sinyal verir; uçağa komutu görev sahnesi gönderir. Keşfedilmemiş hedef gösterilmez (§23).

signal destination_chosen(point: Vector2)
signal return_requested

const Texts := preload("res://scripts/core/texts.gd")

const GRID := 768                 # arazi resminin yatay örnek sayısı (kıyı bloklu görünmesin)
const SHADE := 0.35               # yamaç gölgesinin gücü (batıya bakan yamaç koyulaşır)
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
var unit_m := 0.0                 # bir birimin metre karşılığı (ölçek çubuğu ve menzil yazısı); 0: yazılmaz
var _written: Array[Rect2] = []   # bu karede yazılan yazıların kutuları (çakışma denetimi)
var places: Array = []            # [{name, position: Vector2, below: bool}]: üs adları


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
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
	var cell := _world.x / GRID
	for y in rows:
		var west: float = terrain.get_surface(Vector2(0.5 / GRID, (y + 0.5) / rows) * _world)
		for x in GRID:
			var height: float = terrain.get_surface(Vector2((x + 0.5) / GRID, (y + 0.5) / rows) * _world)
			var color := SEA
			if height > 0.05:   # yamaç gölgesi kabartma hissi verir: dağlar ve vadiler seçilir
				var slope := clampf((height - west) / cell * 2.5, -1.0, 1.0)
				color = LOW.lerp(HIGH, clampf(height / PEAK, 0.0, 1.0))
				color = color.lightened(slope * SHADE) if slope > 0.0 else color.darkened(-slope * SHADE)
			image.set_pixel(x, y, color)
			west = height
	return ImageTexture.create_from_image(image)


func _draw_map() -> void:
	var font := panel.get_theme_default_font()
	panel.draw_texture_rect(_picture, Rect2(Vector2.ZERO, panel.size), false)
	panel.draw_rect(Rect2(Vector2.ZERO, panel.size), OWN_COLOR, false, 2.0)
	var unit := panel.size.x / _world.x
	_written.clear()
	var labels: Array = []   # [yazı, yer, adet]: aynı yerdeki aynı sistemler tek satırda "×n" ile yazılır
	for defense in _defenses:
		if defense.visible and not defense.is_disabled and not defense.is_dormant and not defense.is_onboard():
			var at := to_panel(defense.position)
			var reach: float = _sight.effective_range(defense, defense.weapon_range)
			panel.draw_arc(at, reach * unit, 0.0, TAU, 72, Color(DEFENSE_COLOR, 0.8), 1.5, true)
			panel.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), DEFENSE_COLOR)
			# Dairenin kime ait olduğu ve menzili dairenin üst kenarında yazar.
			var label := str(defense.display_name)
			if unit_m > 0.0:
				label += " · %d km" % roundi(reach * unit_m / 1000.0)
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var spot := Vector2(clampf(at.x - width / 2.0, 4.0, panel.size.x - width - 4.0), clampf(at.y - reach * unit - 4.0, 34.0, panel.size.y - 6.0))
			if at.y - reach * unit < 34.0:   # dairenin üstü harita dışında: yazı sistemin yanında durur
				spot = Vector2(clampf(at.x + 8.0, 4.0, panel.size.x - width - 4.0), at.y - 6.0)
			var same: Array = labels.filter(func(entry: Array) -> bool: return entry[0] == label and (entry[1] as Vector2).distance_to(spot) < 48.0)
			if same.is_empty():
				labels.append([label, spot, 1])
			else:
				same[0][2] += 1
	for entry: Array in labels:
		_place(font, entry[1], str(entry[0]) if entry[2] == 1 else "%s ×%d" % [entry[0], entry[2]], 11, DEFENSE_COLOR)
	for object in _objects:
		if object.visible and not object.is_disabled and not _defenses.has(object):
			panel.draw_circle(to_panel(object.position), 2.0, TARGET_COLOR)
	var home := to_panel(_aircraft.get_base_position())
	var home_name := Texts.t("map.home")
	_place(font, Vector2(clampf(home.x - font.get_string_size(home_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x / 2.0, 4.0, panel.size.x - 60.0), home.y - 12.0), home_name, 13, OWN_COLOR)
	for place: Dictionary in places:
		var size := font.get_string_size(str(place["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var anchor := to_panel(place["position"])
		var spot := Vector2(clampf(anchor.x - size.x / 2.0, 4.0, panel.size.x - size.x - 4.0), anchor.y + (24.0 if place.get("below", false) else -12.0))
		_place(font, spot, str(place["name"]), 13, Color.WHITE)
	panel.draw_rect(Rect2(home - Vector2(6, 6), Vector2(12, 12)), OWN_COLOR, false, 2.0)
	var plane := to_panel(_aircraft.position)
	var nose: Vector2 = _aircraft.get_forward()
	panel.draw_colored_polygon(PackedVector2Array([plane + nose * 10.0, plane - nose * 6.0 + nose.orthogonal() * 6.0,
		plane - nose * 6.0 - nose.orthogonal() * 6.0]), Color.WHITE)
	_text(font, Vector2(10, 20), Texts.t("map.hint"), 14, Color.WHITE)
	_draw_legend(font)
	_draw_scale(font, unit)


## Yazıyı başka yazıyla çakışmayacak ilk yere koyar (aşağı doğru en çok dört satır kayar); yer yoksa yazmaz.
func _place(font: Font, at: Vector2, text: String, size: int, color: Color) -> void:
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	for step in 5:
		var spot := at + Vector2(0, (extent.y + 1.0) * step)
		var box := Rect2(spot - Vector2(0, extent.y), extent)
		if not _written.any(func(other: Rect2) -> bool: return other.intersects(box)):
			_written.append(box)
			_text(font, spot, text, size, color)
			return


## Koyu gölgeli yazı: açık renkli arazide de okunur.
func _text(font: Font, at: Vector2, text: String, size: int, color: Color) -> void:
	panel.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.02, 0.06, 0.09, 0.9))
	panel.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Sol altta işaretlerin anlamı.
func _draw_legend(font: Font) -> void:
	var rows := [["map.legend_aircraft", Color.WHITE], ["map.legend_home", OWN_COLOR], ["map.legend_target", TARGET_COLOR], ["map.legend_defense", DEFENSE_COLOR]]
	var box := Rect2(8.0, panel.size.y - 18.0 * rows.size() - 14.0, 250.0, 18.0 * rows.size() + 8.0)
	panel.draw_rect(box, Color(0.04, 0.09, 0.12, 0.78))
	for i in rows.size():
		var y := box.position.y + 18.0 * i + 13.0
		var mark := Vector2(box.position.x + 12.0, y - 4.0)
		match i:
			0: panel.draw_colored_polygon(PackedVector2Array([mark + Vector2(6, 0), mark + Vector2(-5, -5), mark + Vector2(-5, 5)]), rows[i][1])
			1: panel.draw_rect(Rect2(mark - Vector2(5, 5), Vector2(10, 10)), rows[i][1], false, 2.0)
			2: panel.draw_circle(mark, 3.0, rows[i][1])
			3:
				panel.draw_rect(Rect2(mark - Vector2(3, 3), Vector2(6, 6)), rows[i][1])
				panel.draw_arc(mark, 7.0, 0.0, TAU, 20, rows[i][1], 1.2, true)
		panel.draw_string(font, Vector2(box.position.x + 28.0, y), Texts.t(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


## Sağ altta ölçek çubuğu (yalnız gerçek ölçekli haritada).
func _draw_scale(font: Font, unit: float) -> void:
	if unit_m <= 0.0:
		return
	var km := 50.0
	for candidate in [100.0, 50.0, 20.0, 10.0, 5.0]:   # çubuk haritanın dörtte birini geçmesin
		km = candidate
		if candidate * 1000.0 / unit_m * unit <= panel.size.x * 0.25:
			break
	var length := km * 1000.0 / unit_m * unit
	var right := Vector2(panel.size.x - 14.0, panel.size.y - 14.0)
	panel.draw_rect(Rect2(right - Vector2(length + 12.0, 26.0), Vector2(length + 24.0, 36.0)), Color(0.04, 0.09, 0.12, 0.78))
	panel.draw_line(right - Vector2(length, 0), right, Color.WHITE, 2.0)
	for x in [0.0, length]:
		panel.draw_line(right - Vector2(x, 5.0), right - Vector2(x, -1.0), Color.WHITE, 2.0)
	panel.draw_string(font, right - Vector2(length, 9.0), "%d km" % int(km), HORIZONTAL_ALIGNMENT_CENTER, length, 12, Color.WHITE)
