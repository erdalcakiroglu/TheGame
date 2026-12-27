extends RefCounted
## Yalnızca veri okur. Paketler motor betiği, sahne veya kaynak yolu seçemez.
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")   # birlik dizilişleri (§166)
const MAP_FILES := ["map.json", "vegetation.json", "terrain.bin", "preview.png", "credits.txt"]
const LANGS := ["tr", "en"]
const MAX_JSON := 262144
const STEP := 3
var maps := {}
var missions := {}
var issues := PackedStringArray()
var _reason := ""
var _candidates := []
var _defaults := {}
static var _checked_terrain := {}


# Kurulan sürüm dizinleri değişmez. Yeni süreç her zaman baştan doğrular.
static func _verified(path: String, expected: String, file: FileAccess) -> bool:
	if path.get_file() != "terrain.bin":
		return FileAccess.get_sha256(path) == expected
	var key := [expected, file.get_length(), FileAccess.get_modified_time(path)]
	if _checked_terrain.get(path) == key:
		return true
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	while file.get_position() < file.get_length():
		var size := mini(1048576, file.get_length() - file.get_position())
		var block := file.get_buffer(size)
		if block.size() != size:
			return false
		context.update(block)
	if context.finish().hex_encode() != expected:
		return false
	_checked_terrain[path] = key
	return true


static func roots() -> Array:
	var base := OS.get_executable_path().get_base_dir().path_join("content")
	if OS.has_feature("editor"):
		# --main-pack ile editör ikilisi dışa aktarılan oyunun klasöründen çalıştırılır.
		base = DirAccess.open(".").get_current_dir().path_join("content") if ProjectSettings.globalize_path("res://").is_empty() else "res://content"
	return [base, "user://content"]


## Bitki kuşağı kuralları (KURALLAR §106). Tür adları `package_trees.gd` modelleridir.
const TREE_KINDS := ["pine", "oak", "cypress", "carob", "maple"]
const SHRUB_KINDS := ["maquis", "heather", "phrygana", "cushion"]


static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and value >= low and value <= high


static func _weights(value: Variant, kinds: Array) -> bool:
	return value is Dictionary and value.keys().all(func(k): return kinds.has(k)) \
		and value.values().all(func(w): return _number(w, 0, 100))


## Orman dairesi [x, y, yarıçap] (KURALLAR §140).
static func _disc_valid(d: Variant) -> bool:
	return d is Array and d.size() == 3 and _number(d[0], -100000, 100000) and _number(d[1], -100000, 100000) and _number(d[2], 5, 500)


## Servis yolu (KURALLAR §147): en az iki [x, y] noktalı çizgi.
const ROAD_CLASSES := ["motorway", "road", "track"]   # otoban, asfalt kol, toprak yol (§172)


static func _road_valid(road: Variant) -> bool:
	return road is Array and road.size() >= 2 and road.size() <= 5000 and road.all(_road_point_valid)


static func _road_point_valid(p: Variant) -> bool:
	return p is Array and p.size() == 2 and _number(p[0], -100000, 100000) and _number(p[1], -100000, 100000)


static func vegetation_valid(v: Dictionary) -> bool:
	if not _integer(v.get("seed")) or not _number(v.get("density"), 0.1, 1.5):
		return false
	if not _number(v.get("cluster_area"), 1000, 1e6) or not _number(v.get("cluster_radius"), 1, 500):
		return false
	if not _number(v.get("min_m"), 0, 9000) or not _number(v.get("max_slope"), 0, 10) or not _number(v.get("response_floor"), 0, 1):
		return false
	var noise: Variant = v.get("noise")
	var wet: Variant = v.get("moisture")
	var groves: Variant = v.get("groves")
	var wood: Variant = v.get("woodland")
	if not (noise is Dictionary and _integer(noise.get("seed")) and _number(noise.get("frequency"), 0.00001, 1)):
		return false
	if not (wet is Dictionary and _number(wet.get("west"), -1, 1) and _number(wet.get("north"), -1, 1)):
		return false
	if not (groves is Dictionary and _number(groves.get("max_m"), 0, 9000) and _number(groves.get("max_slope"), 0, 10)
			and _number(groves.get("chance"), 0, 1) and _integer(groves.get("rows")) and _integer(groves.get("cols"))
			and groves.rows <= 20 and groves.cols <= 20 and groves.get("spacing") is Array and groves.spacing.size() == 2
			and groves.spacing.all(func(d): return _number(d, 1, 100))):
		return false
	if not (wood is Dictionary and _number(wood.get("min_m"), 0, 9000) and _number(wood.get("max_slope"), 0, 10)
			and _number(wood.get("min_moisture"), -2, 2) and wood.get("trees") is Array and wood.trees.size() == 2
			and _number(wood.trees[0], 0, 500) and _number(wood.trees[1], -500, 500) and _number(wood.get("open"), 0, 500)
			and _number(wood.get("understory"), 0, 1) and _number(wood.get("mix"), 0, 1)):
		return false
	var belts: Variant = v.get("belts")
	if not belts is Array or belts.is_empty() or belts.size() > 12:
		return false
	var top := 0.0
	for belt: Variant in belts:
		if not (belt is Dictionary and _number(belt.get("to_m"), top + 1, 9000)
				and _weights(belt.get("trees"), TREE_KINDS) and _weights(belt.get("shrubs"), SHRUB_KINDS)):
			return false
		top = belt.to_m
	var response: Variant = v.get("moisture_response")
	if not (response is Dictionary and response.keys().all(func(k): return TREE_KINDS.has(k))
			and response.values().all(func(r): return _number(r, -5, 5))):
		return false
	if not (v.get("tree_line") is Dictionary and v.tree_line.keys().all(func(k): return TREE_KINDS.has(k))
			and v.tree_line.values().all(func(m): return _number(m, 0, 9000))):
		return false
	# Hurmalıklar haritadaki gerçek yerlerine (merkezli koordinat, birim) dikilir; kumul bitkileri kumsala.
	var palms: Variant = v.get("palm_groves")
	if not (palms is Array and palms.size() <= 16):
		return false
	for grove: Variant in palms:
		if not (grove is Dictionary and grove.get("id") is String and grove.get("at") is Array and grove.at.size() == 2
				and grove.at.all(func(c): return _number(c, -1e5, 1e5)) and _number(grove.get("radius"), 1, 500)
				and _integer(grove.get("count")) and grove.count <= 5000 and _number(grove.get("max_m"), 0, 9000)):
			return false
	# Yer işareti hedefleri (isteğe bağlı): tür → harita ortasına göre nokta; inceleme bakışı en yakın örneğe odaklanır.
	var marks: Variant = v.get("landmarks", {})
	if not (marks is Dictionary and marks.keys().all(func(k): return k in ["shore", "olive", "pine", "oak"])
			and marks.values().all(func(p): return _numbers(p, 2, -1e5, 1e5))):
		return false
	var draw: Variant = v.get("draw")
	if not (draw is Dictionary and _number(draw.get("tree"), 100, 20000) and _number(draw.get("shrub"), 50, 5000)
			and _number(draw.get("dune"), 50, 5000) and _number(draw.get("lod_scale"), 0.05, 2)
			and _number(draw.get("detail_reach"), 0, 5000)):
		return false
	var rocks: Variant = v.get("rocks")
	if not (rocks is Dictionary and _integer(rocks.get("seed")) and _number(rocks.get("sample_area"), 500, 1e6)
			and _number(rocks.get("min_m"), 0, 9000) and _number(rocks.get("shore_m"), 0, 9000)
			and _number(rocks.get("shore_slope"), 0, 10) and _number(rocks.get("cliff_slope"), 0, 10)
			and _integer(rocks.get("count")) and rocks.count <= 40 and _number(rocks.get("spread"), 0, 500)
			and rocks.get("radius") is Array and rocks.radius.size() == 2 and _number(rocks.radius[0], 0.1, 50)
			and _number(rocks.radius[1], rocks.radius[0], 50) and _number(rocks.get("inland_scale"), 0.1, 10)
			and rocks.get("draw") is Dictionary and _number(rocks.draw.get("shore"), 50, 20000)
			and _number(rocks.draw.get("limestone"), 50, 20000)):
		return false
	var forests: Variant = v.get("forests", [])
	if not (forests is Array and forests.size() <= 2000 and _number(v.get("forest_spacing", 11), 5, 100)
			and forests.all(_disc_valid)):
		return false
	var roads: Variant = v.get("service_roads", [])
	var style: Variant = v.get("service_road", {})
	if not (roads is Array and roads.size() <= 200 and roads.all(_road_valid) and style is Dictionary
			and _number(style.get("width", 1.6), 0.5, 20) and _number(style.get("step", 4), 1, 40)
			and _number(style.get("lift", 0.25), 0, 5) and _number(style.get("draw", 9000), 100, 40000)
			and _number(style.get("clearance", 2.5), 0, 20) and _number(style.get("road_width", 3.0), 0.5, 20)
			and _number(style.get("dash", 6.0), 0.5, 100)):
		return false
	# Yol sınıfları ve tüneller (KURALLAR §172): sınıf listesi verilmişse her yol parçası için bir sınıf.
	var classes: Variant = v.get("service_road_classes", [])
	var tunnels: Variant = v.get("road_tunnels", [])
	if not (classes is Array and (classes.is_empty() or classes.size() == roads.size()) and classes.all(func(c): return c in ROAD_CLASSES)
			and tunnels is Array and tunnels.size() <= 64 and tunnels.all(func(t): return _numbers(t, 4, -100000, 100000))):
		return false
	var dunes: Variant = v.get("dunes")
	return dunes is Dictionary and _number(dunes.get("sample_area"), 500, 1e6) and _number(dunes.get("max_m"), 0, 50) \
		and _number(dunes.get("max_slope"), 0, 10) and _integer(dunes.get("patch")) and dunes.patch <= 30 \
		and _number(dunes.get("radius"), 0.5, 100)


## Yaz zemini (KURALLAR §107): katman adı → isteğe bağlı doygunluk, parlaklık, [r, g, b] ton çarpanı, döşeme ölçeği
## ve kabartma derinliği (§134).
const GROUND_LAYERS := ["grass", "rock", "sand", "snow"]


static func ground_valid(g: Variant) -> bool:
	if not (g is Dictionary and g.keys().all(func(k): return GROUND_LAYERS.has(k))):
		return false
	for look: Variant in g.values():
		if not (look is Dictionary and look.keys().all(func(k): return k in ["saturation", "brightness", "tint", "uv_scale", "normal_depth"])):
			return false
		if look.has("saturation") and not _number(look.saturation, 0, 2):
			return false
		if look.has("brightness") and not _number(look.brightness, 0.2, 2):
			return false
		if look.has("uv_scale") and not _number(look.uv_scale, 0.01, 1):
			return false
		if look.has("normal_depth") and not _number(look.normal_depth, 0, 2):
			return false
		if look.has("tint") and not (look.tint is Array and look.tint.size() == 3 and look.tint.all(func(c): return _number(c, 0, 3))):
			return false
	return true


static func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_JSON:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data


const NAVAL_SHIPS := ["frigate", "destroyer", "corvette", "patrol", "supply"]
const NAVAL_PIERS := ["pier", "breakwater"]
const NAVAL_BUILDINGS := ["warehouse", "office", "hangar", "tank", "helipad", "tower", "crane"]


## Deniz üsleri (KURALLAR §110): yalnız görüntü. Konumlar harita içinde tam sayı, boyutlar metre.
## İnceleme sahnesinin hazır bakışları: `at` verilmezse odak, kimliği aynı olan yer işaretidir (üs, hava üssü, koru).
static func views_valid(list: Variant, size: Array) -> bool:
	if not list is Array or list.is_empty() or list.size() > 20:
		return false
	var seen := {}
	for view: Variant in list:
		if not view is Dictionary or not _id(view.get("id")) or seen.has(view.id):
			return false
		if view.has("at") and not _point(view.at, size):
			return false
		if not _number(view.get("distance"), 35.0, 60000.0) or not _number(view.get("pitch_deg"), 5.0, 88.0) \
				or not _number(view.get("yaw_deg"), -360.0, 360.0):
			return false
		seen[view.id] = true
	return true


## İnceleme sahnesinin ve ana menüdeki serbest uçuşun açacağı harita: kimlik sırasına göre ilk kurulu paket haritası.
func first_map_id() -> String:
	var ids := maps.keys()
	ids.sort()
	return "" if ids.is_empty() else str(ids[0])


## Eğitim bitince önerilen görev: kimlik sırasına göre ilk paket görevi.
func first_mission_id() -> String:
	var ids := missions.keys()
	ids.sort()
	return "" if ids.is_empty() else str(ids[0])


static func naval_valid(list: Variant, size: Array) -> bool:
	if not list is Array or list.size() > 8:
		return false
	var seen := {}
	for site: Variant in list:
		if not site is Dictionary or not _id(site.get("id")) or seen.has(site.id):
			return false
		seen[site.id] = true
		for key in site.keys():
			if key == "scale" and _number(site[key], 1, 40):
				continue
			if key != "id" and not (key in ["piers", "ships", "buildings", "yards", "fence", "props", "marks", "links"] and site[key] is Array):
				return false
		# Büyütülmüş üssün beton sahası, çiti ve süsleri (KURALLAR §136).
		if site.get("yards", []).size() > 8 or site.get("fence", []).size() > 16 or site.get("props", []).size() > 96 \
				or site.get("marks", []).size() > 32:
			return false
		if site.get("links", []).size() > 8:
			return false
		for item: Variant in site.get("links", []):   # kapı bağlantı yolları (KURALLAR §196)
			if not (item is Dictionary and item.keys() == ["points"] and _places(item.points, size, 2) and item.points.size() <= 6):
				return false
		# Saha boyaları (KURALLAR §195): yol bir çizgi, park yeri ve taralı alan iki köşeli dikdörtgen.
		for item: Variant in site.get("marks", []):
			if not (item is Dictionary and NAVAL_MARKS.has(item.get("kind"))):
				return false
			if item.kind == "road":
				if not (item.keys().size() == 2 and _places(item.get("points"), size, 2) and item.points.size() <= 12):
					return false
			elif not (item.keys().size() == 3 and _place(item.get("from"), size) and _place(item.get("to"), size)
					and item.to[0] > item.from[0] and item.to[1] > item.from[1]):
				return false
		for yard: Variant in site.get("yards", []):
			if not (_numbers(yard, 4, 0, maxf(size[0], size[1])) and yard[2] > yard[0] and yard[3] > yard[1]
					and yard[2] - yard[0] <= 600 and yard[3] - yard[1] <= 600):
				return false
		for item: Variant in site.get("fence", []):
			if not (item is Dictionary and item.keys() == ["points"] and _places(item.points, size, 2)):
				return false
		for item: Variant in site.get("props", []):
			if not (item is Dictionary and _place(item.get("at"), size) and _number(item.get("heading_deg", 0), 0, 360)
					and NAVAL_PROPS.has(item.get("kind"))):
				return false
		for item: Variant in site.get("piers", []):
			if not (item is Dictionary and _point(item.get("at"), size) and _number(item.get("heading_deg"), 0, 360)
					and _number(item.get("length_m"), 10, 1000) and _number(item.get("width_m"), 2, 200)
					and NAVAL_PIERS.has(item.get("kind", "pier")) and NAVAL_PIER_USES.has(item.get("use", "cargo"))):
				return false
		for item: Variant in site.get("ships", []):
			if not (item is Dictionary and _point(item.get("at"), size) and _number(item.get("heading_deg"), 0, 360)
					and _number(item.get("length_m"), 20, 340) and NAVAL_SHIPS.has(item.get("class"))):
				return false
		for item: Variant in site.get("buildings", []):
			if not (item is Dictionary and _point(item.get("at"), size) and _number(item.get("heading_deg", 0), 0, 360)
					and NAVAL_BUILDINGS.has(item.get("kind")) and item.get("size_m") is Array and item.size_m.size() == 3
					and _number(item.size_m[0], 1, 400) and _number(item.size_m[1], 1, 400) and _number(item.size_m[2], 0, 120)):
				return false
		if site.get("piers", []).size() + site.get("ships", []).size() + site.get("buildings", []).size() > 96:
			return false
	return true


const NAVAL_PROPS := ["watchtower", "floodlight", "radar", "truck", "tanker", "armored", "crates", "containers_a", "containers_b",
	"gate", "barrier", "buoy_red", "buoy_green", "pipes", "mast", "generator", "boat", "boom", "drydock", "slipway", "bunker", "flag"]
const NAVAL_MARKS := ["road", "parking", "hatch"]
const NAVAL_PIER_USES := ["cargo", "fuel"]
const AIR_BUILDINGS := ["warehouse", "office", "hangar", "tank", "tower"]
const AIR_KEYS := ["runways", "taxiways", "aprons", "shelters", "buildings", "aircraft", "clear", "fence", "props"]
const AIR_PROPS := ["firestation", "radar", "watchtower", "floodlight", "truck", "tanker", "armored", "crates"]


## Hava üsleri (KURALLAR §112): yalnız görüntü. Konumlar harita içinde (0,1 birim = 1 m hassasiyet), boyutlar metre.
static func air_valid(list: Variant, size: Array) -> bool:
	if not list is Array or list.size() > 4:
		return false
	var seen := {}
	for site: Variant in list:
		if not site is Dictionary or not _id(site.get("id")) or seen.has(site.id):
			return false
		seen[site.id] = true
		for key in site.keys():
			if key == "scale" and _number(site[key], 1, 40):
				continue
			if not (key == "id" or (key in AIR_KEYS and site[key] is Array) or key == "shelter_size_m"):
				return false
		var runways: Variant = site.get("runways")
		if not runways is Array or runways.is_empty() or runways.size() > 4:
			return false
		for item: Variant in runways:
			if not (item is Dictionary and _place(item.get("from"), size) and _place(item.get("to"), size)
					and item.from != item.to and _number(item.get("width_m"), 15, 80) and _numbers(item.get("overrun_m", [0, 0]), 2, 0, 1000)):
				return false
		for item: Variant in site.get("taxiways", []):
			if not (item is Dictionary and _number(item.get("width_m"), 5, 80) and _places(item.get("points"), size, 2)):
				return false
		for key in ["aprons", "clear"]:
			for item: Variant in site.get(key, []):
				if not (item is Dictionary and item.keys() == ["points"] and _places(item.points, size, 3)):
					return false
		if not site.get("shelters", []).is_empty() and not _numbers(site.get("shelter_size_m"), 3, 5, 80):
			return false
		for item: Variant in site.get("shelters", []):
			if not (item is Dictionary and _place(item.get("at"), size) and _number(item.get("heading_deg"), 0, 360)):
				return false
		# Park halindeki uçaklar (KURALLAR §115): yer ve burun yönü.
		for item: Variant in site.get("aircraft", []):
			if not (item is Dictionary and item.keys().size() == 2 and _place(item.get("at"), size)
					and _number(item.get("heading_deg"), 0, 360)):
				return false
		for item: Variant in site.get("buildings", []):
			if not (item is Dictionary and _place(item.get("at"), size) and _number(item.get("heading_deg", 0), 0, 360)
					and AIR_BUILDINGS.has(item.get("kind")) and _numbers(item.get("size_m"), 3, 1, 400)):
				return false
		for item: Variant in site.get("fence", []):
			if not (item is Dictionary and item.keys() == ["points"] and _places(item.points, size, 2)):
				return false
		for item: Variant in site.get("props", []):
			if not (item is Dictionary and _place(item.get("at"), size) and _number(item.get("heading_deg", 0), 0, 360)
					and AIR_PROPS.has(item.get("kind"))):
				return false
		var total := 0
		for key in AIR_KEYS:
			total += site.get(key, []).size()
		if total > 256:
			return false
	return true


## Hava üssü noktası: harita içinde, 0,1 birim hassasiyette.
static func _place(p: Variant, size: Array) -> bool:
	return p is Array and p.size() == 2 and _number(p[0], 0, size[0] - 1) and _number(p[1], 0, size[1] - 1) \
		and absf(p[0] * 10.0 - roundf(p[0] * 10.0)) < 0.001 and absf(p[1] * 10.0 - roundf(p[1] * 10.0)) < 0.001


static func _places(points: Variant, size: Array, minimum: int) -> bool:
	return points is Array and points.size() >= minimum and points.size() <= 64 and points.all(func(p): return _place(p, size))


static func _numbers(value: Variant, count: int, low: float, high: float) -> bool:
	return value is Array and value.size() == count and value.all(func(v): return _number(v, low, high))


static func _id(value: Variant) -> bool:
	return value is String and not value.is_empty() and value[0] >= "a" and value[0] <= "z" and value.length() <= 56 and value.is_valid_ascii_identifier() and value == value.to_lower()


static func _integer(value: Variant, minimum := 1) -> bool:
	return (value is float or value is int) and value >= minimum and value <= 2147483647 and value == floor(value)


static func _point(p: Variant, size: Array) -> bool:
	return p is Array and p.size() == 2 and _integer(p[0], 0) and _integer(p[1], 0) and p[0] < size[0] and p[1] < size[1]


func scan(locations: Array, core_maps: Dictionary, core_missions: Dictionary) -> void:
	_defaults = _json("res://data/terrain_defaults.json")
	for root in locations:
		var dir := DirAccess.open(root)
		if dir == null:
			continue
		for folder in dir.get_directories():
			if folder.begins_with(".") or dir.is_link(ProjectSettings.globalize_path(root.path_join(folder))):
				continue
			var path: String = root.path_join(folder)
			var pack := _read(path, dir)
			if pack.is_empty():
				issues.append(path + ": " + _reason)
			else:
				_candidates.append(pack)
	_candidates.sort_custom(func(a, b): return a.version > b.version if a.id == b.id else a.id < b.id)
	for kind in ["map", "mission"]:
		for pack in _candidates:
			if pack.kind != kind:
				continue
			var entries := maps if kind == "map" else missions
			if core_maps.has(pack.id) or core_missions.has(pack.id) or (kind == "mission" and maps.has(pack.id)):
				issues.append(pack.path + ": reserved ID")
				continue
			if entries.has(pack.id):
				if entries[pack.id].package_version == pack.version:
					issues.append(pack.path + ": duplicate version")
				continue
			var data := _map(pack) if kind == "map" else _mission(pack)
			if data.is_empty():
				issues.append(pack.path + ": invalid data or unavailable map version")
				continue
			data.id = pack.id
			data.package_version = int(pack.version)
			data.translations = pack.translations
			entries[pack.id] = data
			print("Content loaded: ", kind, " ", pack.id, " v", int(pack.version))


func _reject(reason: String) -> Dictionary:
	_reason = reason
	return {}


func _read(path: String, dir: DirAccess) -> Dictionary:
	var absolute := ProjectSettings.globalize_path(path)
	for item in ["manifest.json", "locales"]:
		if dir.is_link(absolute.path_join(item)):
			return _reject("linked metadata: " + item)
	var m := _json(path.path_join("manifest.json"))
	if m.is_empty():
		return _reject("manifest read failed: " + error_string(FileAccess.get_open_error()))
	if m.get("schema") != 1 or not _id(m.get("id")) or not _integer(m.get("version")):
		return _reject("invalid manifest schema, ID or version")
	if m.get("kind") not in ["map","mission"] or not m.get("files") is Dictionary:
		return _reject("invalid kind or files")
	var files := MAP_FILES.duplicate() if m.kind == "map" else ["mission.json"]
	for lang in LANGS:
		files.append("locales/%s.json" % lang)
	if m.files.size() != files.size():
		return _reject("invalid file count")
	for file in files:
		var hash: Variant = m.files.get(file)
		if not hash is String or hash.length() != 64 or dir.is_link(absolute.path_join(file)):
			return _reject("missing hash or linked file: " + file)
		var name := path.path_join(file)
		var handle := FileAccess.open(name, FileAccess.READ)
		var limit := 134217728 if file == "terrain.bin" else (8388608 if file == "preview.png" else MAX_JSON)
		if handle == null or handle.get_length() > limit or not _verified(name, hash, handle):
			return _reject("unreadable file, size limit or checksum mismatch: " + file)
	m.path = path
	m.translations = {}
	for lang in LANGS:
		var t := _json(path.path_join("locales/%s.json" % lang))
		for key in (["name","description"] if m.kind == "mission" else ["name"]):
			var value: Variant = t.get(key)
			if not value is String or value.strip_edges().is_empty() or value.length() > (110 if key == "name" else 2048):
				return _reject("invalid translation: " + lang + "/" + key)
		m.translations[lang] = t
	return m


func _map(pack: Dictionary) -> Dictionary:
	var info := _json(pack.path.path_join("map.json"))
	# Paketin bitki ayarları `terrain_defaults.json › vegetation` kurallarının üzerine yazılır (KURALLAR §106).
	var plants: Dictionary = _defaults.get("vegetation", {}).duplicate(true)
	plants.merge(_json(pack.path.path_join("vegetation.json")), true)
	if _defaults.is_empty() or not _integer(info.get("seed")) or not vegetation_valid(plants) or not ground_valid(_defaults.get("ground")):
		return {}
	var path: String = pack.path.path_join("terrain.bin")
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20 or f.get_buffer(4).get_string_from_ascii() != "GRT2":
		return {}
	var w := f.get_32()
	var h := f.get_32()
	var side := f.get_32()
	var count := f.get_32()
	if w < 1024 or h < 1024 or w % 1024 or h % 1024 or w > 16384 or h > 16384 or w*h > 50331648:
		return {}
	var size := [w * STEP, h * STEP]
	if side != 512 or count < 1 or count > 160 or not _point(info.get("entry"), size):
		return {}
	var seen := {}
	for i in count:
		if f.get_length() - f.get_position() < 12:
			return {}
		var coords := f.get_buffer(8)
		var pos := Vector2i(coords.decode_s32(0), coords.decode_s32(4))
		var length := f.get_32()
		if seen.has(pos) or not Rect2i(-w/1024, -h/1024, w/512, h/512).has_point(pos):
			return {}
		if length < 1 or length > 3145728 or length >= f.get_length() - f.get_position():
			return {}
		seen[pos] = true
		f.seek(f.get_position() + length)
	var png := FileAccess.get_file_as_bytes(pack.path.path_join("preview.png"))
	if png.size() < 24:
		return {}
	var header := StreamPeerBuffer.new()
	header.big_endian = true
	header.data_array = png.slice(16,24)
	if header.get_u32() > 4096 or header.get_u32() > 4096:
		return {}
	var image := Image.new()
	if image.load_png_from_buffer(png) != OK:
		return {}
	var map := _defaults.duplicate(true)
	map.world_size = size
	map.spawn_points = [{"id":"entry", "position":info.entry}]
	# İsteğe bağlı ana üs: görev pistten kalkışla başlar (KURALLAR §109).
	if info.has("base"):
		var base: Variant = info.base
		if not base is Dictionary or not _point(base.get("position"), size) or not base.get("runway_heading_deg") is float \
				or base.runway_heading_deg < 0.0 or base.runway_heading_deg >= 360.0:
			return {}
		map.spawn_points = [{"id":"base", "position":base.position}]
		map.runway_heading_deg = float(base.runway_heading_deg)
		map.has_base = true
	if info.has("endurance_scale"):   # büyük haritada yakıt menzili (KURALLAR §111)
		if not _number(info.endurance_scale, 0.5, 10.0):
			return {}
		map.endurance_scale = float(info.endurance_scale)
	# Harita ölçeği (KURALLAR §117): bir oyun biriminin metre karşılığı. Menziller, üs yapıları, efektler bundan türer.
	if info.has("unit_m"):
		if not _number(info.unit_m, 1.0, 100.0):
			return {}
		map.unit_m = float(info.unit_m)
	if info.has("visual_scale"):   # haritaya özel görsel büyütme payı (KURALLAR §211)
		if not _number(info.visual_scale, 0.2, 3.0):
			return {}
		map.visual_scale = float(info.visual_scale)
	if info.has("views"):   # inceleme sahnesinin hazır bakışları (docs/HARITA_REHBERI.md)
		if not views_valid(info.views, size):
			return {}
		map.views = info.views
	if info.has("naval_bases"):
		if not naval_valid(info.naval_bases, size):
			return {}
		map.naval_bases = info.naval_bases
	if info.has("air_bases"):
		if not air_valid(info.air_bases, size):
			return {}
		map.air_bases = info.air_bases
	map.seed = int(info.seed)
	map.vegetation = plants
	map.terrain_path = path
	map.preview = ImageTexture.create_from_image(image)
	map.fingerprint = (pack.files["map.json"] + pack.files["terrain.bin"]).sha256_text()
	return map


func _mission(pack: Dictionary) -> Dictionary:
	var read: Variant = expand_units(_json(pack.path.path_join("mission.json")))   # tek yerleştirme şeması (§206)
	if read == null:
		return {}
	var spec: Dictionary = read
	if not _id(spec.get("map_id")) or not maps.has(spec.map_id):
		return {}
	var map: Dictionary = maps[spec.map_id]
	if not _integer(spec.get("map_version")) or spec.map_version != map.package_version:
		return {}
	var m := {"category":"operation", "requires":"training_graduation", "map_id":spec.map_id,
		"objective":"recon", "time_limit_seconds":0, "object_spawns":[], "air_defense_spawns":[],
		"fog_zones":[], "scenery":[], "air_start":true}
	# "start": "base" — haritanın ana üssünden yerden kalkış; yoksa havada başlanır.
	match spec.get("start", "air"):
		"base":
			if not map.get("has_base", false):
				return {}
			m.air_start = false
		"air":
			pass
		_:
			return {}
	match spec.get("mode"):
		"free_flight":
			m.free_flight = true
			# İsteğe bağlı: haritanın yer ve deniz unsurları etkin gelir (KURALLAR §159); puansızdır, hasar kalıcı değildir.
			if spec.has("targets") or spec.has("ships") or spec.has("defenses") or spec.has("scenery") or spec.has("field_targets"):
				var free_spawns := _targets(spec.get("targets"), map) if spec.has("targets") else []
				var free_ships: Variant = _ships(spec.get("ships", []), map)
				var free_defenses: Variant = _defenses(spec.get("defenses", []), map)
				var free_units: Variant = _scenery(spec.get("scenery", []), map)
				var free_field: Variant = _field_targets(spec.get("field_targets", []), map)
				if (spec.has("targets") and free_spawns.is_empty()) or free_ships == null or free_defenses == null or free_units == null \
						or free_field == null:
					return {}
				m.scenery = free_units
				m.object_spawns = free_spawns + free_ships + _unit_targets(free_units, map) + free_field
				m.air_defense_spawns = free_defenses
		"route":
			var points: Variant = spec.get("points")
			if not points is Array or points.is_empty() or points.size() > 8:
				return {}
			var seen := {}
			for point in points:
				if not _point(point, map.world_size) or seen.has(str(point)):
					return {}
				seen[str(point)] = true
			m.grade = "easy"
			m.route = [{"need":points.size(), "ordered":true, "points":points}]
		"strike":
			# Taarruz harekâtı (KURALLAR §115): hedefler haritadaki üs parçalarına bağlanır; hasar harekât boyunca kalır.
			var spawns := _targets(spec.get("targets"), map) if spec.has("targets") else []   # üssü olmayan harita: yalnız araçlar (§206)
			var ships: Variant = _ships(spec.get("ships", []), map)
			var defenses: Variant = _defenses(spec.get("defenses", []), map)
			var units: Variant = _scenery(spec.get("scenery", []), map)
			var field: Variant = _field_targets(spec.get("field_targets", []), map)
			if (spec.has("targets") and spawns.is_empty()) or ships == null or defenses == null or units == null or field == null \
					or not _number(spec.get("reward_multiplier", 1.0), 0.1, 10.0):
				return {}
			m.objective = "strike"
			m.object_spawns = spawns + ships + _unit_targets(units, map) + field
			if m.object_spawns.is_empty():   # vurulacak hiçbir şey yok
				return {}
			m.air_defense_spawns = defenses
			m.scenery = units
			m.world_id = pack.id
			m.grade = "hard"
			m.reward_multiplier = float(spec.get("reward_multiplier", 1.0))
		_:
			return {}
	m.fingerprint = ("%s/%s/%s/%s" % [map.fingerprint, map.package_version, int(pack.version), pack.files["mission.json"]]).sha256_text()
	return m



const UNITS_PATH := "res://data/units.json"
## Aile → [hedef liste, görev satırında izinli ek alanlar]. Ortak alanlar: id, unit.
const UNIT_FAMILIES := {
	"defense": ["defenses", ["position"]],
	"field": ["scenery", ["position", "facing_deg", "span"]],
	"target": ["field_targets", ["position", "facing_deg", "patrol"]],
	"ship": ["ships", ["route", "speed", "port", "offset", "dock_seconds", "return_factor"]],
}
static var _unit_types := {}


## Araç kaydı (KURALLAR §206, `data/units.json`): araç tipi kimliği → tanım. Her araç bir kez tanımlanır; görev dosyası
## onu `units` listesinde kimliğiyle çağırır.
static func unit_types() -> Dictionary:
	if _unit_types.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(UNITS_PATH))
		if data is Dictionary and data.get("units") is Array:
			for unit: Variant in data.units:
				if unit is Dictionary and unit.get("id") is String and UNIT_FAMILIES.has(unit.get("family")):
					_unit_types[unit.id] = unit
	return _unit_types


## Tek yerleştirme şeması (§206): `units`: [{id, unit, position, facing_deg?, ...}] listesindeki her satırı aracın
## ailesine göre eski listelere (defenses, scenery, field_targets, ships) dağıtır; o listelerin kendi denetimleri sonra
## çalışır. Eski listeler de yazılabilir, ikisi birleşir. `units` yoksa sözlük olduğu gibi döner; geçersizse null.
static func expand_units(spec: Dictionary) -> Variant:
	if not spec.has("units"):
		return spec
	var list: Variant = spec.units
	if not list is Array or list.size() > 128:
		return null
	var out := spec.duplicate(true)
	out.erase("units")
	var types := unit_types()
	for item: Variant in list:
		if not item is Dictionary or not _id(item.get("id")) or not item.get("unit") is String or not types.has(item.unit):
			return null
		var type: Dictionary = types[item.unit]
		var family: Array = UNIT_FAMILIES[type.family]
		var entry := {"id": item.id}
		for key: String in item.keys():
			if key in ["id", "unit"]:
				continue
			if key not in family[1]:
				return null
			entry[key] = item[key]
		match type.family:
			"defense":
				entry["defense_id"] = type.defense_id
			"field":
				entry["kind"] = type.kind
				entry["target_id"] = type.target_id
				if not entry.has("facing_deg"):
					entry["facing_deg"] = 0.0
				if type.has("tank"):
					entry["tank"] = type.tank
			"target":
				entry["target_id"] = type.target_id
			"ship":
				entry["target_id"] = type.target_id
				entry["class"] = type["class"]
				if not entry.has("speed"):
					entry["speed"] = type.speed
		var name: String = family[0]
		if not out.get(name, []) is Array:
			return null
		out[name] = out.get(name, []) + [entry]
	return out


const SCENERY_KINDS := ["tank_battery", "artillery_battery", "infantry_position", "bridge"]   # kara birlikleri (KURALLAR §93, §161), yol köprüsü (§171)
const TANK_TYPES := ["leopard", "m60", "abrams"]   # tank bataryasının tipi (§165); verilmezse sırayla dağıtılır
const UNIT_VEHICLES := {"tank_battery": "tank", "artillery_battery": "howitzer"}   # bataryada tek tek hedef olan araç (§166)
const FIELD_PART := "field/units/"   # hedef olan birliğin parça yolu öneki (§162)
const PART_LISTS := {"naval_bases": ["piers", "ships", "buildings"], "air_bases": ["runways", "shelters", "buildings", "aircraft"]}


## Üs parçasının harita konumu; yol "<üs>/<liste>/<sıra>" biçimindedir. Pistte `along` (0–1) eksen üzerindeki
## kesme noktasını verir; iskelede orta nokta alınır. Parça yoksa null.
static func part_point(map: Dictionary, path: String, along: float = 0.5) -> Variant:
	var keys := path.split("/")
	if keys.size() != 3 or not keys[2].is_valid_int():
		return null
	for group: String in PART_LISTS:
		for site: Dictionary in map.get(group, []):
			if site.id != keys[0] or keys[1] not in PART_LISTS[group]:
				continue
			var list: Array = site.get(keys[1], [])
			var index := int(keys[2])
			if index < 0 or index >= list.size() or str(index) != keys[2]:
				return null
			var item: Dictionary = list[index]
			if keys[1] == "runways":
				return Vector2(item.from[0], item.from[1]).lerp(Vector2(item.to[0], item.to[1]), along)
			var at := Vector2(item.at[0], item.at[1])
			if keys[1] == "piers":
				at += Vector2.UP.rotated(deg_to_rad(float(item.heading_deg))) * float(item.length_m) * float(site.get("scale", 1.0)) * 0.5 / float(map.get("unit_m", 10.0))
			return at
	return null


## Görev hedefleri: [{id, target_id, part, along?}] → `object_spawns`. Geçersizse boş.
func _targets(list: Variant, map: Dictionary) -> Array:
	if not list is Array or list.is_empty() or list.size() > 96:
		return []
	var seen := {}
	var spawns := []
	for item: Variant in list:
		if not item is Dictionary or not _id(item.get("id")) or not _id(item.get("target_id")) or seen.has(item.id) \
				or not _number(item.get("along", 0.5), 0.0, 1.0):
			return []
		for key: String in item.keys():
			if key not in ["id", "target_id", "part", "parts", "along"]:
				return []
		# Tek parça (`part`) ya da tek hedef sayılan parça kümesi (`parts`, KURALLAR §123).
		var parts: Variant = item.get("parts", [item.get("part")])
		if item.has("part") == item.has("parts") or not parts is Array or parts.is_empty() or parts.size() > 12:
			return []
		var center := Vector2.ZERO
		for part: Variant in parts:
			if not part is String:
				return []
			var at: Variant = part_point(map, part, float(item.get("along", 0.5)))
			if at == null or seen.has("%s@%s" % [part, at]):
				return []
			seen["%s@%s" % [part, at]] = true
			center += at
		center /= float(parts.size())
		seen[item.id] = true
		var spawn := {"id": item.id, "target_id": item.target_id, "part": parts[0], "position": [center.x, center.y]}
		if parts.size() > 1:
			spawn["parts"] = parts.duplicate()
		spawns.append(spawn)
	return spawns


## Karadaki hava savunmaları (KURALLAR §127): [{id, defense_id, position: [x, y]}]. Geçersizse null. Savunma kimliğinin
## katalogda olduğunu görev yükleyicisi denetler.
func _defenses(list: Variant, map: Dictionary) -> Variant:
	if not list is Array or list.size() > 32:
		return null
	var seen := {}
	var spawns := []
	for item: Variant in list:
		if not item is Dictionary or not _id(item.get("id")) or not _id(item.get("defense_id")) or seen.has(item.id) \
				or not _point(item.get("position"), map.world_size):
			return null
		for key: String in item.keys():
			if key not in ["id", "defense_id", "position"]:
				return null
		seen[item.id] = true
		spawns.append({"id": item.id, "defense_id": item.defense_id, "position": item.position.duplicate()})
	return spawns


## Kara birlikleri (KURALLAR §161): [{id, kind, position, facing_deg, target_id?}]. `target_id` verilmişse birlik
## vurulabilir hedeftir (§162), verilmemişse yalnız görüntüdür. Geçersizse null.
func _scenery(list: Variant, map: Dictionary) -> Variant:
	if not list is Array or list.size() > 32:
		return null
	var seen := {}
	var units := []
	for item: Variant in list:
		if not item is Dictionary or not _id(item.get("id")) or item.get("kind") not in SCENERY_KINDS or seen.has(item.id) \
				or not _point(item.get("position"), map.world_size) or not _number(item.get("facing_deg"), 0.0, 360.0):
			return null
		for key: String in item.keys():
			if key not in ["id", "kind", "position", "facing_deg", "target_id", "tank", "span"]:
				return null
		if item.has("span") != (item.kind == "bridge") or (item.has("span") and not _number(item.span, 10.0, 200.0)):
			return null
		if item.has("target_id") and not _id(item.target_id):
			return null
		if item.has("tank") and (item.kind != "tank_battery" or item.tank not in TANK_TYPES):
			return null
		seen[item.id] = true
		var unit := {"id": item.id, "kind": item.kind, "position": item.position.duplicate(), "facing_deg": float(item.facing_deg)}
		if item.has("target_id"):   # vurulabilir birlik (§162): araçları tek tek hedef parçasıdır
			unit["target_id"] = item.target_id
		if item.has("tank"):
			unit["tank"] = item.tank
		if item.has("span"):   # köprünün boyu (birim, §171)
			unit["span"] = float(item.span)
		units.append(unit)
	return units


## Hedef olan birliklerin hedef kayıtları (KURALLAR §162, §166). Parça yolu "field/units/<kimlik>" (birlik tek hedef) ya da
## "field/units/<kimlik>/<sıra>" (bataryanın tek aracı); model birlik görünümündedir.
static func _unit_targets(units: Array, map: Dictionary = {}) -> Array:
	var view: Dictionary = ViewSettings.for_map(ViewSettings.read(), map)
	var layouts: Dictionary = view.get("scenery", {})
	var scale := ViewSettings.unit_draw(view, float(map.get("unit_m", 0.0)), "scenery")   # görünümle aynı ölçek (§204)
	var spawns := []
	for unit: Dictionary in units:
		if not unit.has("target_id"):
			continue
		var mesh := str(UNIT_VEHICLES.get(unit.kind, ""))
		if mesh == "":   # birlik tek hedeftir (piyade mevzii)
			spawns.append({"id": unit.id, "target_id": unit.target_id, "part": FIELD_PART + str(unit.id), "position": unit.position.duplicate()})
			continue
		# Tank ve topçu bataryası (§166): her araç ayrı hedeftir; yeri dizilişten (view3d.json › scenery) hesaplanır.
		var forward := Vector2.UP.rotated(deg_to_rad(float(unit.facing_deg)))
		var right := Vector2(-forward.y, forward.x)
		var index := 0
		for spec: Dictionary in layouts.get(unit.kind, {}).get("units", []):
			if spec.get("mesh") != mesh:
				continue
			var at := Vector2(unit.position[0], unit.position[1]) + (right * float(spec.at[0]) + forward * float(spec.at[1])) * scale
			spawns.append({"id": "%s_%d" % [unit.id, index + 1], "target_id": unit.target_id,
				"part": "%s%s/%d" % [FIELD_PART, unit.id, index], "position": [at.x, at.y]})
			index += 1
	return spawns


## Arazideki serbest hedefler (KURALLAR §179): dağ deposu, yolda gidip gelen konvoy. Üs parçasına bağlı değildir.
## [{id, target_id, position, facing_deg?, patrol?: {to: [x, y], speed}}]. Geçersizse null.
func _field_targets(list: Variant, map: Dictionary) -> Variant:
	if not list is Array or list.size() > 16:
		return null
	var seen := {}
	var spawns := []
	for item: Variant in list:
		if not item is Dictionary or not _id(item.get("id")) or not _id(item.get("target_id")) or seen.has(item.id) \
				or not _point(item.get("position"), map.world_size) or not _number(item.get("facing_deg", 180.0), 0.0, 360.0):
			return null
		for key: String in item.keys():
			if key not in ["id", "target_id", "position", "facing_deg", "patrol"]:
				return null
		seen[item.id] = true
		var spawn := {"id": item.id, "target_id": item.target_id, "position": item.position.duplicate(),
			"facing_deg": float(item.get("facing_deg", 180.0))}
		if item.has("patrol"):
			var patrol: Variant = item.patrol
			if not patrol is Dictionary or patrol.size() != 2 or not _point(patrol.get("to"), map.world_size) \
					or not _number(patrol.get("speed"), 0.1, 40.0) or patrol.to == item.position:
				return null
			spawn["patrol"] = {"to": patrol.to.duplicate(), "speed": float(patrol.speed)}
		spawns.append(spawn)
	return spawns


## Devriye gemisi hedefleri (KURALLAR §123): [{id, target_id, class, speed, route: [[x, y], ...]}]. Geçersizse null.
func _ships(list: Variant, map: Dictionary) -> Variant:
	if not list is Array or list.size() > 16:
		return null
	var seen := {}
	var spawns := []
	for item: Variant in list:
		if not item is Dictionary or not _id(item.get("id")) or not _id(item.get("target_id")) or seen.has(item.id) \
				or item.get("class") not in ["carrier", "frigate", "corvette", "submarine"] or not _number(item.get("speed"), 0.1, 40.0) \
				or not item.get("route") is Array or item.route.size() < 3 or item.route.size() > 16:
			return null
		for point: Variant in item.route:
			if not _point(point, map.world_size):
				return null
		if not _number(item.get("dock_seconds", 0), 0, 1800):
			return null
		var port: Variant = item.get("port", [])   # rotanın başından limandaki yere (§183)
		if not port is Array or port.size() > 6 or not port.all(func(p): return _point(p, map.world_size)):
			return null
		var offset: Variant = item.get("offset", [0, 0])   # görev grubundaki yer: (sancak, ileri), birim (§197)
		if not _numbers(offset, 2, -1000, 1000) or (offset != [0, 0] and float(item.get("dock_seconds", 0)) > 0.0):
			return null
		if item.has("return_factor") and not _number(item.return_factor, 0.1, 2.0):   # gemiye özel dönüş hızı (§198)
			return null
		seen[item.id] = true
		spawns.append({"id": item.id, "target_id": item.target_id, "ship_class": item["class"], "position": item.route[0],
			"route": item.route.duplicate(true), "speed": float(item.speed), "dock_seconds": float(item.get("dock_seconds", 0)),
			"port": port.duplicate(true), "offset": [float(offset[0]), float(offset[1])],
			"return_factor": float(item.get("return_factor", 0.0))})
	return spawns
