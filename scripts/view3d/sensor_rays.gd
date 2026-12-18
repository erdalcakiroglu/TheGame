extends MeshInstance3D
## Burun altındaki sensörden (kamera topu, radar) yerdeki kamera konisine inen ışınlar: yarı saydam bir
## yelpaze ve kenar çizgileri. Görüntüdür; sis açma kuralı uçağın konumundan çalışır (KURALLAR §21).

const ARC_STEPS := 32

var _fan: Material = StandardMaterial3D.new()
var _edge := StandardMaterial3D.new()
var _terrain: RefCounted
var _color := Color.WHITE
var _fan_scale := 1.0   # yelpaze dolgusunun saydamlık çarpanı (gece soluk, KURALLAR §66)


## fan_material: yelpazenin malzemesi (köşe rengini kullanan, hedef çevresinde saydamlaşan, §66); verilmezse düz.
func setup(terrain: RefCounted, color: Color, fan_material: Material = null) -> void:
	_terrain = terrain
	_color = color
	mesh = ImmediateMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if fan_material != null:
		_fan = fan_material
	for mat in [_fan, _edge]:
		if mat is BaseMaterial3D:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.vertex_color_use_as_albedo = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	visible = false


## Yelpaze dolgusu ışıktan etkilenmez; karanlıkta baskın kalmasın diye gün saatine göre soluklaşır. Kenarlar değişmez.
func set_fan_scale(scale: float) -> void:
	_fan_scale = scale


## sensor: ışınların çıktığı nokta; apex: koninin yerdeki tepesi; heading: koni yönü (radyan, 2D açı).
func show_rays(sensor: Vector3, apex: Vector2, radius: float, heading: float, half_angle: float) -> void:
	visible = true
	var arc: Array[Vector3] = []
	for i in ARC_STEPS + 1:
		arc.append(_ground(apex + Vector2.from_angle(heading - half_angle + half_angle * 2.0 * i / ARC_STEPS) * radius))
	var strip := mesh as ImmediateMesh
	strip.clear_surfaces()
	# Yelpaze: sensörde belirgin, yere doğru silikleşir.
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _fan)
	for i in ARC_STEPS:
		for point in [sensor, arc[i], arc[i + 1]]:
			strip.surface_set_color(Color(_color, 0.045 * _fan_scale if point == sensor else 0.0))
			strip.surface_add_vertex(point)
	strip.surface_end()
	# Kenarlar: sensörden koninin iki ucuna ve yerdeki tepesine.
	strip.surface_begin(Mesh.PRIMITIVE_LINES, _edge)
	for end in [arc[0], arc[ARC_STEPS], _ground(apex)]:
		strip.surface_set_color(Color(_color, 0.36))
		strip.surface_add_vertex(sensor)
		strip.surface_set_color(Color(_color, 0.13))
		strip.surface_add_vertex(end)
	strip.surface_end()


func _ground(point: Vector2) -> Vector3:
	return Vector3(point.x, _terrain.get_surface(point) + 4.0, point.y)
