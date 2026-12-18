extends Node
## Görev kartı görselleri (UI/UX v2.0 §22, UI-05): görevin haritası oyunun kendi arazi modelinden
## (TerrainModel) yukarıdan gölgeli kabartma olarak çizilir; üs pisti ve görev bölgesi işaretlenir.
## Harita başına bir kez arka plan iş parçacığında hesaplanır, oyun açık kaldıkça önbellekte tutulur.
## Görev bölgesi hedeflerin tam yerini vermez: hedeflerin ortasına çizilmiş geniş bir halkadır.
## Ekransız çalışmada (testler) arka plan çizimi yapılmaz; resim fonksiyonları doğrudan sınanır.

const TerrainModel := preload("res://scripts/view3d/terrain_model.gd")
const MapVariant := preload("res://scripts/view3d/map_variant.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

signal rendered(mission_id: String, texture: Texture2D)

const SIZE := Vector2i(720, 405)       # 16:9
const PADDING := 160.0                 # m: üs ve görev bölgesinin çevresinde bırakılan pay
const MIN_SPAN := 1400.0               # m: en dar görüntü genişliği
const AREA_MARGIN := 140.0             # m: görev bölgesi halkası en uzak hedefin bu kadar dışından geçer
const GRID := 500.0                    # m: ızgara aralığı
const LIGHT := Vector3(-0.55, -0.65, 0.52)   # kuzeybatıdan gelen ışık (kabartma gölgesi)

const SEA_SHALLOW := Color(0.075, 0.15, 0.19)
const SEA_DEEP := Color(0.035, 0.065, 0.095)
const SAND := Color(0.43, 0.41, 0.32)
const LOWLAND := Color(0.21, 0.27, 0.2)
const UPLAND := Color(0.36, 0.35, 0.26)
const HIGHLAND := Color(0.56, 0.54, 0.49)

static var cache := {}                 # mission_id -> ImageTexture
## WorkerThreadPool görev kimliği -> iş. Statik: çizim, onu başlatan ekran kapansa da arka planda biter ve sonucu
## önbelleğe yazılır (ekrandan çıkış çizimi beklemez); sonraki ekranın `render` çağrısı onu sahiplenir.
static var _tasks := {}


static func preview(id: String, catalog: RefCounted) -> Texture2D:
	var map_id := str(catalog.get_mission(id).get("map_id", ""))
	return catalog.get_map(map_id).get("preview", cache.get(id))


func _ready() -> void:
	set_process(false)


## Önbellekte olmayan görevleri harita başına gruplayıp arka planda çizer; biten her görev için `rendered`.
func render(catalog: RefCounted, mission_ids: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var settings: Dictionary = ViewSettings.read()
	if settings.is_empty():
		return
	var jobs := {}
	for id in mission_ids:
		var mission: Dictionary = catalog.get_mission(str(id))
		if mission.has("package_version") or cache.has(id) or mission.is_empty() or _pending(str(id)):
			continue
		var map_id := str(mission["map_id"])
		if not jobs.has(map_id):
			jobs[map_id] = {"map": MapVariant.map_data(catalog.get_map(map_id), settings),
				"settings": settings.duplicate(true), "missions": [], "images": {}}
		jobs[map_id]["missions"].append([str(id), MapVariant.mission_data(mission, settings)])
	for job in jobs.values():
		_tasks[WorkerThreadPool.add_task(_work.bind(job), false, "mission maps")] = job
	set_process(not _tasks.is_empty())


func _pending(mission_id: String) -> bool:
	for job in _tasks.values():
		if (job["missions"] as Array).any(func(item): return item[0] == mission_id):
			return true
	return false


## İş parçacığında çalışır: sahneye dokunmaz, yalnız iş sözlüğüne resim yazar.
static func _work(job: Dictionary) -> void:
	var model := TerrainModel.new()
	model.build(job["map"], job["settings"])
	var relief := relief_image(model)
	job["images"] = render_batch(relief, model.cell, job["map"], job["missions"])
	model.free_layout()


## Aynı haritada aynı alanı kullanan kartlar tek bir görüntü paylaşır.
## Rotalarda nokta dizilimi de çizildiğinden her görevin kendi görseli vardır.
static func render_batch(relief: Image, cell: float, map_data: Dictionary, missions: Array) -> Dictionary:
	var images := {}
	var areas := {}
	for item in missions:
		var mission: Dictionary = item[1]
		var key: Variant = item[0] if mission.has("route") else mission_area(mission)
		if not areas.has(key):
			areas[key] = mission_image(relief, cell, map_data, mission)
		images[item[0]] = areas[key]
	return images


static func _cache_images(images: Dictionary) -> void:
	var textures := {}
	for id in images:
		var image: Image = images[id]
		if not textures.has(image):
			textures[image] = ImageTexture.create_from_image(image)
		cache[id] = textures[image]


func _process(_delta: float) -> void:
	for task in _tasks.keys():
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		var job: Dictionary = _tasks[task]
		_tasks.erase(task)
		_cache_images(job["images"])
		for id in job["images"]:
			rendered.emit(id, cache[id])
	set_process(not _tasks.is_empty())


## Oyun kapanırken süren çizimler beklenir (iş parçacığı yarıda bırakılamaz). Ekran değişiminde beklenmez.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		finish_all()


## Süren bütün çizimleri bekler ve önbelleğe yazar.
static func finish_all() -> void:
	for task in _tasks.keys():
		WorkerThreadPool.wait_for_task_completion(task)
		var job: Dictionary = _tasks[task]
		_cache_images(job["images"])
	_tasks.clear()


# --- Resim -------------------------------------------------------------------------------------------------------

## Haritanın tamamı: yükseklik örneği başına bir piksel; deniz derinliğe, kara yüksekliğe göre renklenir,
## kuzeybatı ışığıyla gölgelenir.
static func relief_image(model: RefCounted) -> Image:
	var side: int = model.size
	var cell: float = model.cell
	var light := LIGHT.normalized()
	var pixels := PackedByteArray()
	pixels.resize(side * side * 3)
	for y in side:
		for x in side:
			var i := y * side + x
			var h: float = model.heights[i]
			var color: Color
			if h <= 0.0:
				color = SEA_SHALLOW.lerp(SEA_DEEP, clampf(-float(model.coast[i]) / 300.0, 0.0, 1.0))
			else:
				var dx: float = model.heights[y * side + mini(x + 1, side - 1)] - model.heights[y * side + maxi(x - 1, 0)]
				var dy: float = model.heights[mini(y + 1, side - 1) * side + x] - model.heights[maxi(y - 1, 0) * side + x]
				var normal := Vector3(-dx, -dy, 2.0 * cell).normalized()
				var shade := clampf(normal.dot(light), 0.0, 1.0)
				if h < 3.0:
					color = SAND
				elif h < 80.0:
					color = LOWLAND.lerp(UPLAND, (h - 3.0) / 77.0)
				else:
					color = UPLAND.lerp(HIGHLAND, clampf((h - 80.0) / 90.0, 0.0, 1.0))
				color = color * (0.45 + shade * 0.75)
			pixels[i * 3] = clampi(int(color.r * 255.0), 0, 255)
			pixels[i * 3 + 1] = clampi(int(color.g * 255.0), 0, 255)
			pixels[i * 3 + 2] = clampi(int(color.b * 255.0), 0, 255)
	return Image.create_from_data(side, side, false, Image.FORMAT_RGB8, pixels)


## Görevin görüntü alanı (dünya birimi): üssü ve görev bölgesi halkasını payla içine alan 16:9 dikdörtgen.
static func view_rect(map_data: Dictionary, mission: Dictionary) -> Rect2:
	var area := Rect2(_point(map_data["spawn_points"][0]["position"]), Vector2.ZERO)
	var zone := mission_area(mission)
	if not zone.is_empty():
		var reach := Vector2.ONE * float(zone["radius"])
		area = area.expand(zone["center"] - reach).expand(zone["center"] + reach)
	area = area.grow(PADDING + maxf(area.size.x, area.size.y) * 0.06)   # geniş görüntüde kenar payı da büyür
	var aspect := float(SIZE.x) / float(SIZE.y)
	var span := Vector2(maxf(area.size.x, MIN_SPAN), area.size.y)
	span = Vector2(maxf(span.x, span.y * aspect), maxf(span.y, span.x / aspect))
	var world := Vector2(float(map_data["world_size"][0]), float(map_data["world_size"][1]))
	span = Vector2(minf(span.x, world.x), minf(span.y, world.y))
	var origin := (area.get_center() - span * 0.5).clamp(Vector2.ZERO, world - span)
	return Rect2(origin, span)


## Görev bölgesi: hedeflerin ortası ve en uzak hedefi payla içine alan yarıçap (dünya birimi).
static func mission_area(mission: Dictionary) -> Dictionary:
	var spawns: Array = mission.get("object_spawns", [])
	# Aynı dünyadaki diğer harekâtlar bu kartın önizlemesini genişletmemeli.
	if mission.has("route"):
		spawns = []
		for group in mission.route:
			for point in group.points:
				spawns.append({"position": point})
	if mission.has("objective_ids"):
		var ids: Array = mission["objective_ids"]
		spawns = spawns.filter(func(spawn): return ids.has(spawn["id"]))
	if spawns.is_empty():
		return {}
	var center := Vector2.ZERO
	for spawn in spawns:
		center += _point(spawn["position"])
	center /= float(spawns.size())
	var radius := 0.0
	for spawn in spawns:
		radius = maxf(radius, center.distance_to(_point(spawn["position"])))
	return {"center": center, "radius": radius + AREA_MARGIN}


## Kabartmadan görevin alanını keser, büyütür; ızgara, görev bölgesi ve üs pisti çizilir.
static func mission_image(relief: Image, cell: float, map_data: Dictionary, mission: Dictionary) -> Image:
	var rect := view_rect(map_data, mission)
	var source := Rect2i(Vector2i(rect.position / cell), Vector2i((rect.size / cell).max(Vector2.ONE)))
	source = source.intersection(Rect2i(Vector2i.ZERO, relief.get_size()))
	var image := relief.get_region(source)
	image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_CUBIC)
	image.convert(Image.FORMAT_RGBA8)
	var to_pixels := func(point: Vector2) -> Vector2:
		return (point - rect.position) / rect.size * Vector2(SIZE)
	var scale := float(SIZE.x) / rect.size.x   # piksel / metre
	# Izgara (eksenlere paralel, piksel başına bir kez karıştırılır)
	var grid_color := Color(1, 1, 1, 0.07)
	var start := (rect.position / GRID).ceil() * GRID
	var at := start.x
	while at < rect.end.x:
		_grid_line(image, int(to_pixels.call(Vector2(at, 0.0)).x), true, grid_color)
		at += GRID
	at = start.y
	while at < rect.end.y:
		_grid_line(image, int(to_pixels.call(Vector2(0.0, at)).y), false, grid_color)
		at += GRID
	# Görev bölgesi: yarı saydam dolgu ve kesikli halka
	var area := mission_area(mission)
	if not area.is_empty() and not mission.has("route"):
		var center: Vector2 = to_pixels.call(area["center"])
		var radius: float = float(area["radius"]) * scale
		_disc(image, center, radius, Color(UiTokens.WARNING, 0.06))
		var steps := maxi(24, int(radius * TAU / 10.0))
		for i in steps:
			if i % 2 == 0:
				var a := TAU * i / steps
				var b := TAU * (i + 1) / steps
				_line(image, center + Vector2.from_angle(a) * radius, center + Vector2.from_angle(b) * radius, 2.2, UiTokens.WARNING)
	# Yalnız ilk aşamadaki açık rota işaretlerini göster.
	for group in mission.get("route", []):
		if int(group.get("stage", 1)) != 1:
			continue
		var points: Array = group["points"]
		if group.get("ordered", false):
			for i in range(1, points.size()):
				_line(image, to_pixels.call(_point(points[i - 1])), to_pixels.call(_point(points[i])), 2.5, UiTokens.WARNING)
		for point in points:
			var pin: Vector2 = to_pixels.call(_point(point))
			_disc(image, pin, 7.0, UiTokens.BG_BASE)
			_disc(image, pin, 4.5, UiTokens.WARNING)
	# Üs: pist çizgisi ve halka (pist üs noktasının 0,35 boyu gerisinden 0,65 boyu ilerisine uzanır)
	var base := _point(map_data["spawn_points"][0]["position"])
	var direction := Vector2.UP.rotated(deg_to_rad(float(map_data["runway_heading_deg"])))
	var length := float(map_data["runway_length"])
	var from: Vector2 = to_pixels.call(base - direction * length * 0.35)
	var to: Vector2 = to_pixels.call(base + direction * length * 0.65)
	_line(image, from, to, 5.0, UiTokens.BG_BASE)
	_line(image, from, to, 3.0, UiTokens.ACCENT)
	var ring_center: Vector2 = to_pixels.call(base)
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		_line(image, ring_center + Vector2.from_angle(a) * 14.0, ring_center + Vector2.from_angle(b) * 14.0, 2.0, UiTokens.ACCENT)
	return image


static func _point(value: Variant) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


## Kalın çizgi: kısa aralıklarla dolu daireler. Opak renkle kullanılır (üst üste binen noktalar karışır).
static func _line(image: Image, from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var steps := maxi(1, int(from.distance_to(to) / maxf(width * 0.5, 0.75)))
	for i in steps + 1:
		_disc(image, from.lerp(to, float(i) / steps), width * 0.5, color)


## Tek piksel kalınlığında dikey (vertical) veya yatay ızgara çizgisi.
static func _grid_line(image: Image, at: int, vertical: bool, color: Color) -> void:
	var size := image.get_size()
	if at < 0 or at >= (size.x if vertical else size.y):
		return
	for i in (size.y if vertical else size.x):
		var pixel := Vector2i(at, i) if vertical else Vector2i(i, at)
		var mixed := image.get_pixelv(pixel).lerp(Color(color, 1.0), color.a)
		mixed.a = 1.0
		image.set_pixelv(pixel, mixed)


## Dolu daire, kenarı yumuşatılmış.
static func _disc(image: Image, center: Vector2, radius: float, color: Color) -> void:
	var size := image.get_size()
	for y in range(maxi(0, int(center.y - radius - 1.0)), mini(size.y, int(center.y + radius + 2.0))):
		for x in range(maxi(0, int(center.x - radius - 1.0)), mini(size.x, int(center.x + radius + 2.0))):
			var cover := clampf(radius + 0.5 - Vector2(x + 0.5, y + 0.5).distance_to(center), 0.0, 1.0)
			if cover <= 0.0:
				continue
			var mixed := image.get_pixel(x, y).lerp(Color(color, 1.0), color.a * cover)
			mixed.a = 1.0
			image.set_pixel(x, y, mixed)
