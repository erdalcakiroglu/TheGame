extends Node3D
## Jet uçağın kanat uçlarından geriye uzanan hava izi (KURALLAR §148). Yalnız görüntüdür.
## Noktalar dünya konumunda tutulur (düğüm `top_level`); yaşları oyun zamanıyla ilerler: duraklatınca iz donar.

const JUMP := 400.0   # uç bundan uzağa sıçrarsa (uçak değişimi, yeniden yerleşme) eski iz silinir

var settings := {}    # data/view3d.json › jet_trail: min_speed, seconds, width, alpha, color
var _sides: Array = [[], []]   # her uç için [konum, yaş]
var _mesh := ImmediateMesh.new()


func _init() -> void:
	top_level = true
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance := MeshInstance3D.new()
	instance.mesh = _mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func clear() -> void:
	_sides = [[], []]
	_mesh.clear_surfaces()


func point_count() -> int:
	return _sides[0].size() + _sides[1].size()


## tips: iki kanat ucunun dünya konumu. active: yeni iz bırakılır; kapalıyken eskiler sönerek biter.
func advance(tips: Array, active: bool, game_delta: float) -> void:
	if game_delta <= 0.0 or settings.is_empty():
		return
	var life := float(settings["seconds"])
	for side in 2:
		var trail: Array = _sides[side]
		for point in trail:
			point[1] += game_delta
		while not trail.is_empty() and trail[0][1] >= life:
			trail.pop_front()
		if not trail.is_empty() and (trail[-1][0] as Vector3).distance_to(tips[side]) > JUMP:
			trail.clear()
		if active:
			trail.append([tips[side], 0.0])
	_rebuild(life)


func _rebuild(life: float) -> void:
	_mesh.clear_surfaces()
	var color := Color(str(settings["color"]))
	var half := float(settings["width"]) / 2.0
	for trail: Array in _sides:
		if trail.size() < 2:
			continue
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in trail.size():
			var at: Vector3 = trail[i][0]
			var along: Vector3 = trail[mini(i + 1, trail.size() - 1)][0] - trail[maxi(i - 1, 0)][0]
			var side := along.cross(Vector3.UP).normalized()
			var age := clampf(float(trail[i][1]) / life, 0.0, 1.0)
			color.a = float(settings["alpha"]) * (1.0 - age)
			for edge in [-1.0, 1.0]:
				_mesh.surface_set_color(color)
				_mesh.surface_add_vertex(at + side * half * (1.0 + age) * edge)
		_mesh.surface_end()
