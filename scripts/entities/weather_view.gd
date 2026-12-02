extends Node2D
## Hava durumu görünümü: dünya renk tonu (CanvasModulate) ve yarı saydam bulutlar.
## Bulut yerleşimi görsel rastgelelik akışıdır (oyun zarlarından ayrı, haritanın seed'inden türetilir).
## Arayüz (CanvasLayer) renk tonundan etkilenmez.

var tint_color := Color.WHITE
var _clouds: Array = []    # her öğe: [merkez Vector2, yarıçap float]
var _cloud_color := Color.WHITE
var _modulate_node: CanvasModulate


func setup(weather_data: Dictionary, world_size: Vector2, visual_seed: int) -> void:
	var visual: Dictionary = weather_data["visual"]
	tint_color = Color.html(visual["tint"])
	_cloud_color = Color.html(visual["cloud_color"])
	_cloud_color.a = float(visual["cloud_alpha"])
	if _modulate_node == null:
		_modulate_node = CanvasModulate.new()
		add_child(_modulate_node)
	_modulate_node.color = tint_color
	var rng := RandomNumberGenerator.new()
	rng.seed = visual_seed
	var radius_range: Array = visual["cloud_radius_range"]
	_clouds.clear()
	for i in int(visual["cloud_count"]):
		_clouds.append([
			Vector2(rng.randf() * world_size.x, rng.randf() * world_size.y),
			rng.randf_range(float(radius_range[0]), float(radius_range[1]))])
	queue_redraw()


func get_cloud_count() -> int:
	return _clouds.size()


func _draw() -> void:
	for cloud in _clouds:
		var c: Vector2 = cloud[0]
		var r: float = cloud[1]
		draw_circle(c, r, _cloud_color)
		draw_circle(c + Vector2(r * 0.7, r * 0.2), r * 0.75, _cloud_color)
		draw_circle(c + Vector2(-r * 0.7, r * 0.25), r * 0.7, _cloud_color)


func get_clouds() -> Array:
	return _clouds.duplicate(true)
