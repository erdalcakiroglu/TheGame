extends Node3D
## Uçak önizleme sahnesi (UI/UX v2.0 §19, UI-04): koyu stüdyo zemini, anahtar/dolgu/kenar ışıkları, tek uçak modeli
## ve modeli çerçeveleyen kamera. Hangar önizlemesi ve kart görselleri bunu kullanır. Yalnızca görünümdür:
## oyun mantığı çalışmaz, oyundaki uçak örneği taşınmaz (model katalogdan yeniden kurulur).

const AircraftCatalog := preload("res://scripts/view3d/aircraft/catalog.gd")
const Models := preload("res://scripts/view3d/models.gd")

const FOV := 34.0
const START_YAW := -38.0      # derece; burun kameraya üç çeyrek açıyla bakar
const START_PITCH := 20.0
const MIN_PITCH := 6.0
const MAX_PITCH := 60.0
const MIN_ZOOM := 0.5
const MAX_ZOOM := 1.4
const SPIN_DEGREES_PER_SECOND := 6.0
const DEFAULT_ZOOM := 0.78   # kanat uçları kadraja sığar; küre hesabı uçağı küçük gösterir

var camera: Camera3D
var model: Node3D
var environment: Environment
var spinning := true          # kullanıcı sürüklemiyorken yavaş döner
var yaw := START_YAW
var pitch := START_PITCH
var zoom := DEFAULT_ZOOM
var _radius := 10.0
var _target := Vector3.ZERO


## glow / shadows: kalite kademesi (data/view3d.json › quality). transparent: kart görseli için saydam zemin.
func build(glow: bool, shadows: bool, transparent := false) -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR if transparent else Environment.BG_COLOR
	environment.background_color = Color(0.043, 0.07, 0.105)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.62, 0.7)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = glow
	environment.glow_intensity = 0.4
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-30.0), 0)
	key.light_energy = 1.25
	key.light_color = Color(1.0, 0.97, 0.92)
	key.shadow_enabled = shadows
	add_child(key)
	var rim := DirectionalLight3D.new()   # arkadan vurgu rengine yakın kenar ışığı
	rim.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(150.0), 0)
	rim.light_energy = 0.9
	rim.light_color = Color(0.45, 0.86, 0.78)
	add_child(rim)
	if not transparent:
		var floor_mesh := CylinderMesh.new()
		floor_mesh.top_radius = 1.0
		floor_mesh.bottom_radius = 1.0
		floor_mesh.height = 0.02
		floor_mesh.radial_segments = 64
		var floor := Models.part(self, floor_mesh, Vector3(0, -0.01, 0), Models.material(Color(0.018, 0.026, 0.036), 1.0))
		floor.name = "Floor"
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.1
	camera.far = 2000.0
	add_child(camera)
	camera.current = true


## Modeli değiştirir. Bilinmeyen tipte false döner (önizleme boş kalır, akış durmaz).
func show_aircraft(type_id: String, title: String, model_scale: float) -> bool:
	if model != null:
		model.queue_free()
		model = null
	if not AircraftCatalog.BUILDERS.has(type_id):
		return false
	model = AircraftCatalog.build(type_id, title)
	model.scale = Vector3.ONE * model_scale
	add_child(model)
	var bounds := body_bounds(model)
	var center := bounds.get_center() * model_scale
	model.position = Vector3(-center.x, -bounds.position.y * model_scale, -center.z)   # zemine oturur, ortalanır
	_radius = maxf(bounds.size.length() * model_scale * 0.5, 1.0)
	_target = Vector3(0, bounds.size.y * model_scale * 0.4, 0)
	var floor: Node3D = get_node_or_null("Floor")
	if floor != null:
		floor.scale = Vector3(_radius * 0.92, 1, _radius * 0.92)
	place_camera()
	return true


func _process(delta: float) -> void:
	if spinning and camera != null and model != null:
		yaw += SPIN_DEGREES_PER_SECOND * delta
		place_camera()


## Fare sürüklemesi (piksel): sağa-sola döndürür, yukarı-aşağı bakış açısını sınırlı değiştirir.
func orbit(delta_pixels: Vector2) -> void:
	yaw -= delta_pixels.x * 0.35
	pitch = clampf(pitch + delta_pixels.y * 0.25, MIN_PITCH, MAX_PITCH)
	place_camera()


## Tekerlek: sınırlı yakınlaştırma (factor < 1 yaklaşır).
func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	place_camera()


func place_camera() -> void:
	if camera == null:
		return
	var distance := _radius / sin(deg_to_rad(FOV) * 0.5) * zoom
	var direction := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -deg_to_rad(pitch)).rotated(Vector3.UP, deg_to_rad(yaw))
	camera.position = _target + direction * distance
	camera.look_at(_target, Vector3.UP)


## Gövdenin (istasyon ve pervane hariç) model ölçeğindeki sınır kutusu.
static func body_bounds(body: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent().name.begins_with("Station") or mesh.name.begins_with("Propeller"):
			continue
		var local := Transform3D()
		var node: Node3D = mesh
		while node != body:
			local = node.transform * local
			node = node.get_parent()
		var box: AABB = local * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds
