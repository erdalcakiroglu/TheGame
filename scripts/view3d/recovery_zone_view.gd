extends Node3D
## Toplama alanı işareti (KURALLAR §70): paraşütle inen uçağın indiği düz alanın kenarında turuncu-beyaz işaret
## panoları, ortada turuncu çarpı, alanın sınırını gösteren ince halka ve kenarda rüzgâr tulumu (rüzgâr paraşütü
## sürükler). Yalnızca görünümdür; sahne yalnız paraşütle inen uçak seçiliyken gösterir.

const Models := preload("res://scripts/view3d/models.gd")

const PANELS := 12
const PANEL := Vector3(6.0, 0.3, 2.2)     # işaret panosu (dünya birimi)
const CROSS := Vector3(18.0, 0.3, 2.6)    # ortadaki çarpının bir kolu
const POLE := 11.0                        # rüzgâr tulumu direği
const ORANGE := Color(0.95, 0.38, 0.05)
const WHITE := Color(0.92, 0.92, 0.88)

var windsock: Node3D


## center, radius: toplama alanı (harita düzlemi, dünya birimi). ground: Vector2 → zemin yüksekliği.
func build(center: Vector2, radius: float, ground: Callable) -> void:
	position = Vector3(center.x, float(ground.call(center)), center.y)
	var orange := Models.material(ORANGE, 0.8)
	var white := Models.material(WHITE, 0.8)
	for i in PANELS:
		var angle := TAU * i / PANELS
		var spot := center + Vector2(cos(angle), sin(angle)) * radius
		var panel := Models.part(self, Models.box(PANEL), _local(spot, ground, PANEL.y / 2.0), orange if i % 2 == 0 else white)
		panel.rotation.y = -angle - PI / 2.0   # pano çembere teğet
	for turn in [PI / 4.0, -PI / 4.0]:
		var arm := Models.part(self, Models.box(CROSS), _local(center, ground, CROSS.y / 2.0 + 0.05), orange)
		arm.rotation.y = turn
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.7
	ring.outer_radius = radius + 0.7
	ring.rings = 96
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.albedo_color = Color(ORANGE, 0.35)
	var outline := Models.part(self, ring, Vector3(0, 0.4, 0), line)
	outline.scale = Vector3(1, 0.1, 1)
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var foot := center + Vector2(1, 1).normalized() * (radius + 8.0)
	var base := _local(foot, ground, 0.0)
	Models.part(self, Models.cylinder(0.25, 0.35, POLE, 8), base + Vector3(0, POLE / 2.0, 0), Models.material(Color(0.7, 0.72, 0.74), 0.4, 0.5))
	windsock = Node3D.new()
	windsock.position = base + Vector3(0, POLE - 0.5, 0)
	add_child(windsock)
	Models.part(windsock, Models.cylinder(0.45, 1.2, 6.0, 10), Vector3(3.0, 0, 0), orange, Vector3(0, 0, -PI / 2.0))


## wind_to: rüzgârın estiği yön (harita düzlemi).
func set_wind(wind_to: Vector2) -> void:
	if wind_to != Vector2.ZERO:
		windsock.rotation.y = -wind_to.angle()


func _local(point: Vector2, ground: Callable, height: float) -> Vector3:
	return Vector3(point.x, float(ground.call(point)) + height, point.y) - position
