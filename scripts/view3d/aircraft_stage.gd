extends Node3D
## Uçak önizleme sahnesi (UI/UX v2.0 §19, UI-04): koyu stüdyo zemini, anahtar/dolgu/kenar ışıkları, tek uçak modeli
## ve modeli çerçeveleyen kamera. Hangar önizlemesi ve kart görselleri bunu kullanır. Yalnızca görünümdür:
## oyun mantığı çalışmaz, oyundaki uçak örneği taşınmaz (model katalogdan yeniden kurulur).

const AircraftCatalog := preload("res://scripts/view3d/aircraft/catalog.gd")
const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const FOV := 34.0
const START_YAW := -38.0      # derece; burun kameraya üç çeyrek açıyla bakar
const START_PITCH := 20.0
const MIN_PITCH := 6.0
const MAX_PITCH := 60.0
const MIN_ZOOM := 0.5
const MAX_ZOOM := 1.4
const SPIN_DEGREES_PER_SECOND := 6.0
const DEFAULT_ZOOM := 1.0    # 1 = uçak her dönüş açısında kadraja tam sığar (FIT_MARGIN payıyla)
const FIT_MARGIN := 1.08     # kadraj kenarında bırakılan pay (uzaklık çarpanı)
const FIT_LAYERS := 8        # dönüş profili: yükseklik dilimi sayısı
const FIT_STEPS := 24        # dönüş profili: dilim başına çevre noktası

var camera: Camera3D
var model: Node3D
var environment: Environment
var spinning := true          # kullanıcı sürüklemiyorken yavaş döner
var fit_any_yaw := true       # true: her dönüş açısında sığar (dönen önizleme); false: yalnız bu açıda sığar (kart)
var fit_aspect := 0.0         # > 0: görsel en çok bu en/boy oranına kırpılır (kart); uçak dikeyde o banda sığdırılır
var yaw := START_YAW
var pitch := START_PITCH
var _underwing_view := false
var zoom := DEFAULT_ZOOM
var _radius := 10.0
var _target := Vector3.ZERO
var _points := PackedVector3Array()   # kadraja sığacak noktalar (_target'a göre, model ölçeğinde)
var _profile := PackedVector3Array()  # her dönüş açısını kapsayan çevre noktaları


func _ready() -> void:
	get_viewport().size_changed.connect(place_camera)   # önizleme paneli boyut değiştirince yeniden sığdırır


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
## on_launcher: rampalı uçak römorkunun üstünde gösterilir (hangar önizlemesi); false ise uçak tek başına (kart görseli).
func show_aircraft(type_id: String, title: String, model_scale: float, on_launcher := true) -> bool:
	if model != null:
		model.queue_free()
		model = null
	if not AircraftCatalog.BUILDERS.has(type_id):
		return false
	model = AircraftCatalog.build_display(type_id, title) if on_launcher else AircraftCatalog.build(type_id, title)
	model.scale = Vector3.ONE * model_scale
	add_child(model)
	# Uçan kanat üstten iki askıyı da örter. Yük adedi değişirken kameraya dokunma.
	# Sabit kart görüntüsünün kendi açısı vardır.
	var underwing := fit_any_yaw and type_id == "uav_anka3"
	if underwing != _underwing_view:
		_underwing_view = underwing
		yaw = -158.0 if underwing else START_YAW
		pitch = MIN_PITCH if underwing else START_PITCH
	if underwing:
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(24, -155, 0)
		fill.light_energy = 0.8
		fill.light_specular = 0.0
		model.add_child(fill)
	var bounds := body_bounds(model)
	var center := bounds.get_center() * model_scale
	model.position = Vector3(-center.x, -bounds.position.y * model_scale, -center.z)   # zemine oturur, ortalanır
	_radius = maxf(bounds.size.length() * model_scale * 0.5, 1.0)
	_target = Vector3(0, bounds.size.y * model_scale * 0.5, 0)
	_collect_points(model_scale)
	var floor: Node3D = get_node_or_null("Floor")
	if floor != null:
		floor.scale = Vector3(_radius * 0.92, 1, _radius * 0.92)
	place_camera()
	return true


## Önizlemede kanat altı mühimmatı (KURALLAR §42): rounds istasyon sırasıyla mühimmat kimlikleri; fazlası çizilmez,
## boş kalan istasyonda mühimmat görünmez. Model yoksa ya da istasyonsuzsa bir şey yapmaz.
func show_stores(rounds: Array, scales: Dictionary, shapes: Dictionary) -> void:
	if model == null:
		return
	Kit.show_stores(Kit.stations_of(model), rounds, scales, shapes)


## Önizlemede görünen mühimmatların biçimleri (istasyon sırasıyla).
func get_shown_shapes() -> Array:
	var shown: Array = []
	if model == null:
		return shown
	for station in Kit.stations_of(model):
		var store: Node3D = station.get_node("Store")
		if store.visible:
			shown.append("+".join(store.get_children().filter(func(m): return m.visible).map(func(m): return str(m.name))))
	return shown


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
	var direction := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -deg_to_rad(pitch)).rotated(Vector3.UP, deg_to_rad(yaw))
	camera.position = _target + direction * fit_distance(direction) * zoom
	camera.look_at(_target, Vector3.UP)


## Kameranın `direction` yönünden bakınca modelin bütün noktalarının görüş alanına (FIT_MARGIN payıyla) sığdığı
## en kısa uzaklık. Nokta q için kamera uzayında derinlik d − q·D, yatay q·R, dikey q·U'dur; |q·R| / (d − q·D)
## ≤ tan(yatay yarım açı) koşulu d ≥ q·D + |q·R| / tan(...) verir. Dikey için aynısı.
func fit_distance(direction: Vector3) -> float:
	var points := _profile if fit_any_yaw else _points
	if points.is_empty():
		return _radius / sin(deg_to_rad(FOV) * 0.5)
	var size := Vector2(get_viewport().get_visible_rect().size) if is_inside_tree() else Vector2(16, 9)
	var aspect := size.x / maxf(size.y, 1.0)
	var tan_y := tan(deg_to_rad(FOV) * 0.5) / FIT_MARGIN
	var tan_x := tan_y * aspect
	if fit_aspect > aspect:   # görsel daha geniş bir alana kırpılarak konacak: uçak ortadaki bantta kalsın
		tan_y = tan_x / fit_aspect
	var right := Vector3.UP.cross(direction).normalized()
	var up := direction.cross(right)
	var distance := 0.0
	for q in points:
		var depth := q.dot(direction)
		distance = maxf(distance, maxf(depth + absf(q.dot(right)) / tan_x, depth + absf(q.dot(up)) / tan_y))
	return maxf(distance, camera.near * 2.0)


## Modelin köşe noktalarını (istasyon ve pervane hariç, body_bounds ile aynı parçalar) toplar ve her dönüş
## açısını kapsayan profili kurar: her yükseklik diliminde en uzak yatay yarıçapta bir çember.
func _collect_points(model_scale: float) -> void:
	_points = PackedVector3Array()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var skipped: bool = mesh.get_parent().name.begins_with("Station") or mesh.name.begins_with("Propeller")
		if skipped or mesh.mesh == null or not mesh.is_visible_in_tree():   # gizli parça (ör. sönük ışık halesi) sayılmaz
			continue
		var local := Transform3D()
		var node: Node3D = mesh
		while node != model:
			local = node.transform * local
			node = node.get_parent()
		for surface in mesh.mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				_points.append((local * vertex) * model_scale + model.position - _target)
	_profile = PackedVector3Array()
	if _points.is_empty():
		return
	var low := INF
	var high := -INF
	for q in _points:
		low = minf(low, q.y)
		high = maxf(high, q.y)
	var reach := PackedFloat32Array()
	reach.resize(FIT_LAYERS)
	for q in _points:
		var layer := clampi(int((q.y - low) / maxf(high - low, 0.001) * FIT_LAYERS), 0, FIT_LAYERS - 1)
		reach[layer] = maxf(reach[layer], Vector2(q.x, q.z).length())
	for layer in FIT_LAYERS:
		for y in [lerpf(low, high, float(layer) / FIT_LAYERS), lerpf(low, high, float(layer + 1) / FIT_LAYERS)]:
			for step in FIT_STEPS:
				var angle := TAU * step / FIT_STEPS
				_profile.append(Vector3(cos(angle) * reach[layer], y, sin(angle) * reach[layer]))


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
