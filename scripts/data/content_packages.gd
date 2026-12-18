extends RefCounted
## Yalnızca veri okur. Paketler motor betiği, sahne veya kaynak yolu seçemez.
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


static func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_JSON:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data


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
	var plants := _json(pack.path.path_join("vegetation.json"))
	if _defaults.is_empty() or not _integer(info.get("seed")) or not _integer(plants.get("seed")):
		return {}
	var density: Variant = plants.get("density")
	if not (density is float or density is int) or density < 0.1 or density > 1.5:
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
	if pack.id == "girit" and size != [30720,12288]:
		return {}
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
	map.seed = int(info.seed)
	map.vegetation = plants
	map.terrain_path = path
	map.preview = ImageTexture.create_from_image(image)
	map.fingerprint = (pack.files["map.json"] + pack.files["terrain.bin"]).sha256_text()
	return map


func _mission(pack: Dictionary) -> Dictionary:
	var spec := _json(pack.path.path_join("mission.json"))
	if pack.id == "girit_recon" and (spec.get("map_id") != "girit" or spec.get("mode") != "free_flight"):
		return {}
	if not _id(spec.get("map_id")) or not maps.has(spec.map_id):
		return {}
	var map: Dictionary = maps[spec.map_id]
	if not _integer(spec.get("map_version")) or spec.map_version != map.package_version:
		return {}
	var m := {"category":"operation", "requires":"training_graduation", "map_id":spec.map_id,
		"objective":"recon", "time_limit_seconds":0, "object_spawns":[], "air_defense_spawns":[],
		"fog_zones":[], "scenery":[], "air_start":true}
	match spec.get("mode"):
		"free_flight":
			m.free_flight = true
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
		_:
			return {}
	m.fingerprint = ("%s/%s/%s/%s" % [map.fingerprint, map.package_version, int(pack.version), pack.files["mission.json"]]).sha256_text()
	return m
