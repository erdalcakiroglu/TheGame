extends SceneTree
## CatalogLoader testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_catalog_loader.gd
## Geçici dosyalar user://catalog_test/ altına yazılır.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const TMP_DIR := "user://catalog_test"

var _failed := 0
var _total := 0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	_test_valid_data()
	_test_missing_field()
	_test_wrong_type()
	_test_duplicate_id()
	_test_invalid_reference()
	_test_range_error()
	_test_world_bounds_spawn()
	_test_syntax_error()
	_test_missing_file()
	_test_multiple_errors_reported()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _test_valid_data() -> void:
	var loader := CatalogLoader.new()
	_check("gerçek veri geçerli", loader.load_all(), loader.errors)
	_check("araç kimlikle çözülür", not loader.get_aircraft("uav_01").is_empty(), [])
	_check("harita kimlikle çözülür", not loader.get_map("island_01").is_empty(), [])
	_check("bilinmeyen kimlik boş döner", loader.get_map("yok").is_empty(), [])


func _test_missing_field() -> void:
	var errs := _run({"aircraft": func(d): d["aircraft"][0].erase("game_stats")})
	_expect_error("eksik alan (game_stats)", errs, "game_stats")


func _test_wrong_type() -> void:
	var errs := _run({"aircraft": func(d): d["aircraft"][0]["game_stats"]["move_speed"] = "hızlı"})
	_expect_error("yanlış tip (move_speed)", errs, "move_speed")


func _test_duplicate_id() -> void:
	var errs := _run({"maps": func(d): d["maps"].append(d["maps"][0].duplicate(true))})
	_expect_error("tekrarlı id", errs, "tekrarlı id")


func _test_invalid_reference() -> void:
	var errs := _run({"settings": func(d): d["start_aircraft_id"] = "yok_01"})
	_expect_error("geçersiz referans", errs, "geçersiz referans")


func _test_range_error() -> void:
	var errs := _run({"settings": func(d): d["input_settings"]["zoom_min"] = 5.0})
	_expect_error("aralık hatası (zoom_min > zoom_max)", errs, "zoom_min")


func _test_world_bounds_spawn() -> void:
	var errs := _run({"maps": func(d): d["maps"][0]["spawn_points"][0]["position"] = [5000, 10]})
	_expect_error("spawn harita dışında", errs, "sınırları dışında")


func _test_syntax_error() -> void:
	var paths := _write_variant({})
	var f := FileAccess.open(paths["maps"], FileAccess.WRITE)
	f.store_string("{ \"schema_version\": 1, \"maps\": [ }")
	f.close()
	var loader := CatalogLoader.new()
	_check("JSON sözdizimi hatası reddedilir", not loader.load_all(paths), [])
	_expect_error("JSON sözdizimi mesajı", loader.errors, "sözdizimi")


func _test_missing_file() -> void:
	var paths := _write_variant({})
	paths["aircraft"] = TMP_DIR + "/yok.json"
	var loader := CatalogLoader.new()
	_check("eksik dosya reddedilir", not loader.load_all(paths), [])
	_expect_error("eksik dosya mesajı", loader.errors, "bulunamadı")


func _test_multiple_errors_reported() -> void:
	var errs := _run({
		"aircraft": func(d): d["aircraft"][0]["game_stats"]["hp"] = -5,
		"maps": func(d): d["maps"][0]["visual"]["sea_color"] = "mavi",
	})
	_check("birden fazla hata birlikte raporlanır", errs.size() >= 2, errs)


# --- Yardımcılar ---

## Gerçek veriyi okur, verilen değişiklikleri uygular, geçici dosyaya yazar. Anahtarlar: settings/maps/aircraft.
func _write_variant(mutations: Dictionary) -> Dictionary:
	var paths := {}
	for key in CatalogLoader.DEFAULT_PATHS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CatalogLoader.DEFAULT_PATHS[key]))
		if mutations.has(key):
			mutations[key].call(data)
		var path: String = "%s/%s.json" % [TMP_DIR, key]
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		paths[key] = path
	return paths


func _run(mutations: Dictionary) -> PackedStringArray:
	var loader := CatalogLoader.new()
	var ok := loader.load_all(_write_variant(mutations))
	if ok:
		return PackedStringArray()
	return loader.errors


func _expect_error(test_name: String, errs: PackedStringArray, needle: String) -> void:
	var found := false
	for e in errs:
		if needle in e:
			found = true
	_check(test_name, found, errs)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
