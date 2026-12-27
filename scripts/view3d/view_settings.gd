extends RefCounted
## 3D görünüm ayarları (data/view3d.json) ve arazinin bu bilgisayarda kurulup kurulamayacağı.

const PATH := "res://data/view3d.json"
const REQUIRED := ["model_scale", "cell_size", "altitudes", "start_altitude", "climb_rate",
	"terrain_clearance", "terrain_follow", "quality", "daytime", "effects", "steering", "aircraft_damage", "crash", "attack", "soldiers", "camp", "landing", "river", "vegetation", "mountain_height_per_width", "mountain_radius_per_width", "base_flat_height",
	"base_flat_radius", "base_flat_core", "runway_flat", "chase_camera", "inside_camera", "airbase", "overlay_clearing", "target_highlight", "aircraft_motion", "range_scale",
	"site_leveling", "roads", "traffic", "scenery"]

const SCALE_RATIOS := ["factor", "site_clear", "fit_min", "fit_step", "skip", "ship_lighten", "wake_length"]   # büyütme katsayısı olmayan alanlar


## Ayarlar eksik veya bozuksa boş sözlük döner ve `errors` doldurulur.
static func read(errors: PackedStringArray = PackedStringArray()) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary:
		errors.append("view3d.json could not be read or is invalid JSON.")
		return {}
	for key in REQUIRED:
		if not data.has(key):
			errors.append("view3d.json: field '%s' is missing." % key)
			return {}
	var levels: Variant = data["altitudes"]
	# Dört kademe: Çok alçak ve Alçak burada, Orta ve Yüksek uçağın tavanından gelir (aircraft.json › altitude).
	if not levels is Array or levels.size() != 4 or not levels[0].has("height") or not levels[0].has("meters") \
			or not levels[1].has("height") or not levels[1].has("meters") \
			or int(data["start_altitude"]) < 0 or int(data["start_altitude"]) >= levels.size():
		errors.append("view3d.json: 'altitudes' must have four levels (height and meters in the first two) or 'start_altitude' is invalid.")
		return {}
	return data


## Tek ölçek kuralı (KURALLAR §204): bir aracın çizim ölçeği, birim / metre. Gerçek ölçekli haritada
## `target_visual_scale.units` (türe özel katsayı varsa o) / harita ölçeği; eski haritada `model_scale`.
static func unit_draw(settings: Dictionary, unit_m: float, id := "") -> float:
	return unit_enlarge(settings, id) / unit_m if unit_m > 0.0 else float(settings.get("model_scale", 2.5))


## Haritanın büyütme payı (`map.json › visual_scale`, KURALLAR §211): araç, gemi ve pist hedefi katsayıları onunla
## çarpılır; oranlar (ağaçsız alan payı, iz boyu) değişmez. Pay 1 ise ayarlar olduğu gibi döner.
static func for_map(settings: Dictionary, map: Dictionary) -> Dictionary:
	var share := float(map.get("visual_scale", 1.0))
	if share == 1.0 or not settings.has("target_visual_scale"):
		return settings
	var copy := settings.duplicate()
	var setting: Dictionary = settings["target_visual_scale"].duplicate()
	for key: String in setting:
		if not SCALE_RATIOS.has(key):
			setting[key] = float(setting[key]) * share
	copy["target_visual_scale"] = setting
	return copy


## Araçların görsel büyütmesi: türe özel katsayı yazılmışsa o, yoksa ortak `units`.
static func unit_enlarge(settings: Dictionary, id := "") -> float:
	var setting: Dictionary = settings.get("target_visual_scale", {})
	return float(setting.get(id, setting.get("units", 25.0)))


## Arazi eklentisi ve dokular varsa 3D açılabilir.
static func is_supported() -> bool:
	return ClassDB.class_exists("Terrain3D") and FileAccess.file_exists("res://assets/textures3d/grass_color.jpg")
