extends Node3D
## Hava üssü: pist, taksi yolu, apron, hangarlar, kontrol kulesi, yakıt tankları, araçlar, çit ve ışıklar.
## Yalnızca görünümdür. Aynı malzemeli parçalar tek ağda birleştirilir (az çizim çağrısı).
## Yerel eksenler: z pist boyunca (kalkış yönü -z), x pistin sağı; başlangıç noktası üs konumudur.

const Models := preload("res://scripts/view3d/models.gd")

const RUNWAY_WIDTH := 30.0
## Uçağın pistten orta hangarın içine izlediği yol (üs eksenlerinde).
const HANGAR_PATH: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 30), Vector3(55, 0, 30), Vector3(55, 0, -18), Vector3(90, 0, -18)]

const ASPHALT := Color(0.09, 0.095, 0.1)
const CONCRETE := Color(0.27, 0.27, 0.25)
const PAINT := Color(0.8, 0.8, 0.78)
const YELLOW := Color(0.75, 0.55, 0.05)
const WALL := Color(0.5, 0.47, 0.39)
const ROOF := Color(0.3, 0.33, 0.34)
const DARK := Color(0.07, 0.08, 0.09)
const GLASS := Color(0.08, 0.17, 0.22)
const STEEL := Color(0.55, 0.57, 0.58)
const OLIVE := Color(0.22, 0.26, 0.14)
const RED := Color(0.55, 0.1, 0.07)

var _batches := {}   # malzeme anahtarı -> [SurfaceTool, Material]


## Hangar yolunda 0..1 oranındaki nokta ve gidiş yönü (üs eksenlerinde): {point, direction}.
static func hangar_pose(ratio: float) -> Dictionary:
	var total := 0.0
	for i in HANGAR_PATH.size() - 1:
		total += HANGAR_PATH[i].distance_to(HANGAR_PATH[i + 1])
	var left := clampf(ratio, 0.0, 1.0) * total
	for i in HANGAR_PATH.size() - 1:
		var length := HANGAR_PATH[i].distance_to(HANGAR_PATH[i + 1])
		if left <= length or i == HANGAR_PATH.size() - 2:
			return {"point": HANGAR_PATH[i].move_toward(HANGAR_PATH[i + 1], left),
				"direction": HANGAR_PATH[i].direction_to(HANGAR_PATH[i + 1])}
		left -= length
	return {}


func build(runway_length: float) -> void:
	var middle := -runway_length * 0.15   # pistin ortası üs noktasının ilerisindedir
	_runway(middle, runway_length)
	_apron()
	for z in [-52.0, -18.0, 16.0]:
		_hangar(Vector3(88, 0, z))
	_tower(Vector3(84, 0, 52))
	_fuel(Vector3(-44, 0, 30))
	_barracks(Vector3(-46, 0, -34))
	_truck(Vector3(46, 0, 36), 0.4)
	_truck(Vector3(52, 0, -66), -1.2)
	_truck(Vector3(-34, 0, 4), PI / 2.0)
	_fence()
	_commit()


func _runway(middle: float, length: float) -> void:
	_box(Vector3(RUNWAY_WIDTH, 0.4, length), Vector3(0, 0.5, middle), ASPHALT, 0.9)
	for i in int(length / 22.0):
		_box(Vector3(1.0, 0.1, 10), Vector3(0, 0.76, middle - length / 2.0 + 11 + i * 22), PAINT)
	for side in [-1.0, 1.0]:
		var end: float = middle + side * (length / 2.0 - 8.0)
		for i in 6:   # eşik çizgileri
			var x := (i - 2.5) * 4.2
			if absf(x) > 2.0:
				_box(Vector3(2.0, 0.1, 11), Vector3(x, 0.76, end), PAINT)
		_box(Vector3(0.5, 0.1, length - 4.0), Vector3(side * (RUNWAY_WIDTH / 2.0 - 1.0), 0.76, middle), PAINT)
	# Işıklar: kenarlar sarımsı beyaz, kalkış başı yeşil, uç kırmızı
	for i in int(length / 20.0) + 1:
		var z := middle - length / 2.0 + i * 20.0
		for side in [-1.0, 1.0]:
			_light(Vector3(side * (RUNWAY_WIDTH / 2.0 + 1.5), 0.9, z), Color(1.0, 0.9, 0.55))
	for i in 7:
		var x := (i - 3) * 4.6
		_light(Vector3(x, 0.9, middle + length / 2.0 + 2.0), Color(0.2, 1.0, 0.35))
		_light(Vector3(x, 0.9, middle - length / 2.0 - 2.0), Color(1.0, 0.2, 0.15))


func _apron() -> void:
	_box(Vector3(76, 0.4, 150), Vector3(68, 0.4, -12), CONCRETE, 0.95)
	for z in [-70.0, 30.0]:   # taksi yolları
		_box(Vector3(16, 0.4, 14), Vector3(23, 0.45, z), CONCRETE, 0.95)
		_box(Vector3(40, 0.1, 0.6), Vector3(35, 0.72, z), YELLOW)
	_box(Vector3(0.6, 0.1, 100), Vector3(55, 0.68, -20), YELLOW)
	for z in [-52.0, -18.0, 16.0]:   # hangar önü yönlendirme çizgileri
		_box(Vector3(20, 0.1, 0.6), Vector3(65, 0.68, z), YELLOW)


## Kemer çatılı hangar; kapısı piste bakar.
func _hangar(at: Vector3) -> void:
	_box(Vector3(24, 8, 26), at + Vector3(0, 4, 0), WALL)
	var arch := _cylinder(13.0, 13.0, 24.4, 20)
	var lie := Basis(Vector3(0, 0, 1), PI / 2.0) * Basis.from_scale(Vector3(0.5, 1, 1))   # yatık ve basık
	_add(arch, Transform3D(lie, at + Vector3(0, 8, 0)), ROOF, 0.55, 0.35)
	_box(Vector3(0.6, 7.2, 20), at + Vector3(-12.2, 3.6, 0), DARK, 0.5, 0.4)
	for z in [-5.0, 0.0, 5.0]:   # kapı kanatları
		_box(Vector3(0.7, 7.2, 0.35), at + Vector3(-12.3, 3.6, z), STEEL, 0.5, 0.4)
	_box(Vector3(0.9, 1.0, 22), at + Vector3(-12.2, 7.7, 0), STEEL, 0.5, 0.4)
	for x in [-6.0, 2.0, 8.0]:
		_box(Vector3(3, 1.6, 26.4), at + Vector3(x, 5.2, 0), GLASS, 0.15, 0.7)


func _tower(at: Vector3) -> void:
	_box(Vector3(16, 6, 14), at + Vector3(0, 3, 0), WALL)
	_box(Vector3(16.8, 0.8, 14.8), at + Vector3(0, 6.3, 0), ROOF, 0.6, 0.3)
	_box(Vector3(16.2, 1.6, 10), at + Vector3(0, 3.4, 0), GLASS, 0.15, 0.7)
	_box(Vector3(6, 18, 6), at + Vector3(0, 15, 0), WALL.lightened(0.1))
	_add(_cylinder(7.2, 6.0, 1.0, 8), Transform3D(Basis(), at + Vector3(0, 24.4, 0)), CONCRETE)
	_add(_cylinder(6.4, 5.0, 4.4, 8), Transform3D(Basis(), at + Vector3(0, 27.0, 0)), GLASS, 0.1, 0.8)
	_add(_cylinder(4.0, 7.4, 1.6, 8), Transform3D(Basis(), at + Vector3(0, 30.0, 0)), ROOF, 0.5, 0.4)
	_add(_cylinder(0.2, 0.35, 9.0, 6), Transform3D(Basis(), at + Vector3(0, 35.0, 0)), STEEL, 0.4, 0.6)
	_light(at + Vector3(0, 39.8, 0), Color(1.0, 0.2, 0.15))


func _fuel(at: Vector3) -> void:
	_box(Vector3(26, 0.5, 34), at + Vector3(0, 0.4, 0), CONCRETE, 0.95)
	for z in [-10.0, 0.0, 10.0]:
		_add(_cylinder(3.4, 3.4, 18.0, 16), Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), at + Vector3(0, 4.4, z)),
			Color(0.66, 0.66, 0.6), 0.4, 0.45)
		for x in [-6.0, 6.0]:
			_box(Vector3(1.2, 2.4, 5), at + Vector3(x, 1.5, z), DARK)
		_box(Vector3(18.4, 0.7, 0.7), at + Vector3(0, 7.9, z), RED)
	_box(Vector3(0.8, 0.8, 24), at + Vector3(10.2, 1.4, 0), STEEL, 0.4, 0.6)


func _barracks(at: Vector3) -> void:
	for z in [-16.0, 6.0]:
		var here := at + Vector3(0, 0, z)
		_box(Vector3(18, 5, 12), here + Vector3(0, 2.5, 0), WALL.darkened(0.15))
		_box(Vector3(19, 0.8, 13), here + Vector3(0, 5.3, 0), RED.darkened(0.35), 0.7)
		_box(Vector3(18.2, 1.4, 9), here + Vector3(0, 3.0, 0), GLASS, 0.15, 0.7)


func _truck(at: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var put := func(mesh: Mesh, offset: Vector3, color: Color, basis := Basis()):
		_add(mesh, Transform3D(turn * basis, at + turn * offset), color, 0.8)
	put.call(Models.box(Vector3(4.4, 1.2, 11)), Vector3(0, 1.8, 0), OLIVE)
	put.call(Models.box(Vector3(4.4, 2.8, 3)), Vector3(0, 3.4, -3.8), OLIVE.lightened(0.1))
	put.call(Models.box(Vector3(4.5, 1.0, 1.8)), Vector3(0, 4.0, -4.5), GLASS)
	put.call(_cylinder(1.9, 1.9, 6.4, 12), Vector3(0, 3.9, 1.6), STEEL.darkened(0.2), Basis(Vector3.RIGHT, PI / 2.0))
	for x in [-2.3, 2.3]:
		for z in [-3.6, 1.6, 4.2]:
			put.call(_cylinder(1.1, 1.1, 0.8, 10), Vector3(x, 1.1, z), DARK, Basis(Vector3(0, 0, 1), PI / 2.0))


## Pistin iki ucu açık kalır; çit yalnızca yanlarda ve geride.
func _fence() -> void:
	for x in [-66.0, 112.0]:
		for i in 19:
			_box(Vector3(0.5, 3.4, 0.5), Vector3(x, 1.7, -104.0 + i * 10.0), STEEL.darkened(0.35))
		for y in [1.6, 3.0]:
			_box(Vector3(0.2, 0.2, 180), Vector3(x, y, -14), STEEL.darkened(0.35))
	for i in 17:
		var x := -66.0 + i * 11.125
		if absf(x) > RUNWAY_WIDTH:
			_box(Vector3(0.5, 3.4, 0.5), Vector3(x, 1.7, 76), STEEL.darkened(0.35))
			_box(Vector3(11, 0.2, 0.2), Vector3(x, 3.0, 76), STEEL.darkened(0.35))


func _light(at: Vector3, color: Color) -> void:
	_add(Models.box(Vector3(0.9, 0.7, 0.9)), Transform3D(Basis(), at), color, 0.5, 0.0, true)


func _box(size: Vector3, at: Vector3, color: Color, roughness := 0.85, metallic := 0.0) -> void:
	_add(Models.box(size), Transform3D(Basis(), at), color, roughness, metallic)


func _cylinder(top: float, bottom: float, height: float, sides: int) -> CylinderMesh:
	var mesh := Models.cylinder(top, bottom, height, sides)
	mesh.rings = 0
	return mesh


func _add(mesh: Mesh, at: Transform3D, color: Color, roughness := 0.85, metallic := 0.0, glow := false) -> void:
	var key := "%s %.2f %.2f %s" % [color.to_html(), roughness, metallic, glow]
	if not _batches.has(key):
		var material := Models.material(color, roughness, metallic)
		if glow:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_batches[key] = [SurfaceTool.new(), material]
	(_batches[key][0] as SurfaceTool).append_from(mesh, 0, at)


func _commit() -> void:
	for batch in _batches.values():
		var instance := MeshInstance3D.new()
		instance.mesh = (batch[0] as SurfaceTool).commit()
		instance.material_override = batch[1]
		add_child(instance)
	_batches.clear()
