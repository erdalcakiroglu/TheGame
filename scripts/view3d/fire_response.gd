extends Node3D
## Her araç kendi servis yolunda ilerler, müdahale sonrası geri döner.
const Models := preload("res://scripts/view3d/models.gd")
const DROPS := 96
var _home: Vector3
var _lights: Array[MeshInstance3D] = []
var _nozzle: MeshInstance3D
var water := MultiMeshInstance3D.new()


func setup(at: Vector3, factor: float) -> void:
	_home = at
	position = at
	rotation.y = PI
	scale = Vector3.ONE * factor
	for side in [-1, 1]:
		var mat := Models.material(Color("ff2715") if side < 0 else Color("236aff"))
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 5
		_lights.append(Models.part(self, Models.box(Vector3(1.4, 0.45, 0.68)), Vector3(side * 0.8, 4.65, -4.6), mat))
	_nozzle = Models.part(self, Models.box(Vector3(0.55, 0.55, 2.8)), Vector3(0, 5, -2), Models.material(Color("596666")))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = Models.box(Vector3.ONE)
	batch.instance_count = DROPS
	water.multimesh = batch
	var spray := Models.material(Color(0.76, 0.91, 1, 0.66))
	spray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spray.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.material_override = spray
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.visible = false
	add_child(water)


func respond(age: float, site: Vector3) -> void:
	var travel := smoothstep(0.5, 6.0, age) - smoothstep(14, 20, age)
	position.z = lerpf(_home.z, site.z - 3.5, travel)
	spray_at(age, site)


func spray_at(age: float, site: Vector3) -> void:
	for i in 2:
		_lights[i].material_override.emission_enabled = age > 0 and age < 20 and int(age * 6) % 2 == i
	water.visible = age >= 6.0 and age < 14.0
	if not water.visible:
		_nozzle.rotation = Vector3.ZERO
		return
	var start := _nozzle.position
	var end := transform.affine_inverse() * (site + Vector3(0, 0, sin(age * 2) * 1.6))
	# Hangarın arka duvarını geçmeden önce suyu çatı yüksekliğine çıkar.
	var high := end.y > 20.0
	var arc := Vector3.UP * (54.0 if high else 22.0)
	var horizontal := (end - start) * Vector3(1, 0, 1)
	_nozzle.basis = Basis.looking_at(end - start + arc - (horizontal * 0.94 if high else Vector3.ZERO), Vector3.UP)
	for i in DROPS:
		var t := fposmod(age * 1.6 + float(i) / DROPS, 1.0)
		var point := start.lerp(end, t) + arc * t * (1.0 - t)
		if high:
			point += horizontal * (t * t * t - t) * 0.94
		point += Vector3(sin(i * 3.7), cos(i * 4.5), sin(i * 8.1)) * t * t * 1.05
		var width := 0.17 + t * 0.23
		var tangent := end - start + arc * (1.0 - 2.0 * t)
		if high:
			tangent += horizontal * (3.0 * t * t - 1.0) * 0.94
		var basis := Basis.looking_at(tangent, Vector3.UP)
		water.multimesh.set_instance_transform(i, Transform3D(basis.scaled_local(Vector3(width, width, 0.72)), point))
