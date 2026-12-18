extends VBoxContainer
## Uçuş paneli. Standart hareket komutunu kullanır, oyun saatini değiştirmez.
const Texts := preload("res://scripts/core/texts.gd")
var route: RefCounted
var aircraft: Node2D
var info := Label.new()
var chart := Control.new()
var buttons := GridContainer.new()
var _revision := -1
var _selected := ""
var _pins := {}


func setup(plan: RefCounted, plane: Node2D) -> void:
	route = plan
	aircraft = plane
	add_child(info)
	info.add_theme_font_size_override("font_size", 14)
	chart.custom_minimum_size = Vector2(225, 126)
	chart.mouse_filter = Control.MOUSE_FILTER_STOP
	chart.gui_input.connect(_chart_input)
	chart.draw.connect(_draw_chart)
	add_child(chart)
	buttons.columns = 4
	add_child(buttons)
	for stop in route.stops:
		var button := Button.new()
		button.custom_minimum_size = Vector2(55, 32)
		button.add_theme_font_size_override("font_size", 14)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_choose.bind(stop))
		buttons.add_child(button)
	_process(0)


func _choose(stop: Dictionary) -> void:
	if route.available(stop) and aircraft.command_move(stop.at):
		_selected = stop.id
		_revision = -1


func _process(_delta: float) -> void:
	if route == null or route.revision == _revision:
		return
	_revision = route.revision
	chart.queue_redraw()
	var progress: Vector2i = route.progress()
	var complete := progress.x == progress.y
	var empty: bool = route.capacity > 0 and route.cargo == 0
	var lines := PackedStringArray()
	if complete:
		lines.append(Texts.t("result.reason.survey_done" if aircraft.free_flight else "route.done"))
	elif route.capacity > 0:
		lines.append(Texts.t("route.refill") if empty else "%s %d/%d" % [Texts.t("route.load"), route.cargo, route.capacity])
	elif route.groups.size() == 1 and route.groups[0].get("ordered", false):
		lines.append("%s %d" % [Texts.t("route.next"), progress.x + 1])
	elif int(route.groups[-1].get("stage", 1)) > 1:
		lines.append("%s %d/2" % [Texts.t("route.stage"), route.stage])
	else:
		lines.append(Texts.t("route.choose"))
	for g in route.groups.size():
		var group: Dictionary = route.groups[g]
		if complete or int(group.get("stage", 1)) != route.stage or not group.has("label"):
			continue
		var key := str(group.label)
		var caption := key.to_upper() if key.length() == 1 else Texts.t("route." + key)
		lines.append("%s %d/%d" % [caption, route.done_in(g), group.need])
	info.text = "  ·  ".join(lines)
	buttons.visible = not complete and not empty
	chart.visible = buttons.visible
	for i in route.stops.size():
		var stop: Dictionary = route.stops[i]
		var button: Button = buttons.get_child(i)
		var group: Dictionary = route.groups[stop.group]
		button.visible = int(group.get("stage", 1)) == route.stage
		button.disabled = not route.available(stop)
		var mark := str(route.caption(stop))
		if route.capacity > 0:
			mark += " %d/%d" % [route.counts.get(stop.id, 0), group.units]
		elif button.disabled and route.counts.has(stop.id):
			mark = "✓ " + mark
		elif not button.disabled and _selected == stop.id:
			mark = "› " + mark
		button.text = mark
		button.tooltip_text = "%d, %d" % [stop.at.x, stop.at.y]


## Etkin aşamanın kuzey yukarı yerleşimi. Düğme ve sahne aynı numarayı kullanır.
func _draw_chart() -> void:
	var points: Array = route.stops.filter(func(stop): return int(route.groups[stop.group].get("stage", 1)) == route.stage)
	if points.is_empty():
		return
	var bounds := Rect2(points[0].at, Vector2.ZERO)
	for stop in points:
		bounds = bounds.expand(stop.at)
	var zoom := minf((chart.size.x - 36) / maxf(1, bounds.size.x), (chart.size.y - 30) / maxf(1, bounds.size.y))
	chart.draw_rect(Rect2(Vector2.ZERO, chart.size), Color("091e2bea"))
	for n in 6:
		var x := n * chart.size.x / 6
		var y := n * chart.size.y / 6
		chart.draw_line(Vector2(x, 0), Vector2(x, chart.size.y), Color("24414d"))
		chart.draw_line(Vector2(0, y), Vector2(chart.size.x, y), Color("24414d"))
	_pins.clear()
	var previous := {}
	for stop in points:
		var p: Vector2 = chart.size * 0.5 + (stop.at - bounds.get_center()) * zoom
		# Sık noktaların numaraları üst üste gelmesin.
		var best := p
		var spacing := _gap(p)
		if spacing < 24:
			for d in 16:
				var trial := (p + Vector2.RIGHT.rotated(d * TAU / 16) * 23).clamp(Vector2(12, 12), chart.size - Vector2(12, 12))
				var gap := _gap(trial)
				if gap > spacing:
					best = trial
					spacing = gap
				if spacing >= 24:
					break
		p = best
		_pins[stop.id] = p
		if route.groups[stop.group].get("ordered", false) and previous.has(stop.group):
			chart.draw_dashed_line(previous[stop.group], p, Color("9baeba"), 1.5, 4)
		previous[stop.group] = p
	for stop in points:
		var p: Vector2 = _pins[stop.id]
		var active: bool = route.available(stop)
		var tint := Color("67e8d3") if active else Color("8295a2")
		if active and _selected == stop.id:
			tint = Color("ffd175")
		chart.draw_circle(p, 11, tint)
		chart.draw_string(ThemeDB.fallback_font, p + Vector2(-12, 4), route.caption(stop), HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color("071c27"))


func _gap(at: Vector2) -> float:
	var gap := INF
	for pin in _pins.values():
		gap = minf(gap, at.distance_to(pin))
	return gap


func _chart_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for stop in route.stops:
			if _pins.has(stop.id) and event.position.distance_to(_pins[stop.id]) <= 11.0:
				_choose(stop)
				chart.accept_event()
				return
