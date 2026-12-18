extends RefCounted
## Askıya alınmış görevin kaydı (SAVE-01): tek dosya, tek yuva. Kariyer kaydından (SaveService) ayrıdır; kariyere
## yalnız görev bitince yazıldığı için bu dosyayı atmak krediyi ve filoyu etkilemez.
## Yazma önce geçici dosyaya yapılır (yarım kayıt kalmaz). Okunamayan veya başka veriyle alınmış kayıt yüklenmez.
## Dosya: {save_version, game_version, catalog_hash, summary, setup, state} — ayrıntı docs/SAVE-00_RAPOR.md.

const SAVE_VERSION := 1
const SaveService := preload("res://scripts/core/save_service.gd")

## Kaydın dayandığı oyun verisi: bunlardan biri değişirse kayıt eski değerlere göre alınmıştır ve yüklenmez.
const DATA_PATHS := ["res://data/game_settings.json", "res://data/maps.json", "res://data/missions.json",
	"res://data/aircraft.json", "res://data/ground_targets.json", "res://data/munitions.json",
	"res://data/air_defense.json", "res://data/weather.json", "res://data/view3d.json"]

## Boşsa kariyer kaydının yanındadır (user://save.json → user://mission_save.json): kariyer kaydını ayıran test,
## görev kaydını da ayırmış olur. Testler doğrudan da verebilir.
static var path := ""
## Testler veri değişikliğini taklit etmek için verir; oyunda boştur.
static var forced_catalog_hash := ""


static func file_path() -> String:
	if path != "":
		return path
	return SaveService.path.get_base_dir().path_join("mission_" + SaveService.path.get_file())


static func exists() -> bool:
	return FileAccess.file_exists(file_path())


## Görev durumunu yazar. payload: {summary, setup, state}.
static func write(payload: Dictionary) -> bool:
	var data: Dictionary = _encode(payload)
	data["save_version"] = SAVE_VERSION
	data["game_version"] = str(ProjectSettings.get_setting("application/config/version", ""))
	data["catalog_hash"] = catalog_hash()
	var target := file_path()
	var temporary := target + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_error("Could not write mission save: %s" % temporary)
		return false
	file.store_string(JSON.stringify(data, "", false, true))
	file.close()
	if DirAccess.rename_absolute(temporary, target) != OK:
		push_error("Could not replace mission save: %s" % target)
		return false
	return true


## Dönen sözlük: {status, data, error}. status: "none" (kayıt yok) | "ok" | "corrupt" (okunamıyor) |
## "version" (daha yeni/eski kayıt biçimi) | "catalog" (oyun verisi değişmiş). Yalnız "ok" yüklenebilir.
# Girit'in çekirdekten ayrıldığı tek geçiş. Diğer veri değişikliklerine izin vermez.
const PRE_PACKAGES := "19ef7716893657d37255db93ebedb9da0d3634d7e9e5428ac1ac9f368a641a01"
const FIRST_CORE := "5a23d562684c097f13ccafbb5ede47101a4acb80c78573559e22e013fbac4f69"
const FIRST_GIRIT := "a00fcebf6a1a5f5076034d92521a4e9461e689812ec5116b7d7e07b38114440c"


static func read(catalog: RefCounted = null, source := "") -> Dictionary:
	if source == "":
		source = file_path()
	if not FileAccess.file_exists(source):
		return {"status": "none", "data": {}, "error": ""}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(source)) != OK:
		return {"status": "corrupt", "data": {}, "error": "JSON syntax error (line %d): %s" % [json.get_error_line(), json.get_error_message()]}
	var data: Variant = _decode(json.data)
	if typeof(data) != TYPE_DICTIONARY:
		return {"status": "corrupt", "data": {}, "error": "mission save root must be an object"}
	for key in ["summary", "setup", "state"]:
		if typeof(data.get(key)) != TYPE_DICTIONARY:
			return {"status": "corrupt", "data": {}, "error": "mission save: '%s' must be an object" % key}
	if int(data.get("save_version", 0)) != SAVE_VERSION:
		return {"status": "version", "data": data, "error": "unsupported mission save version: %s" % data.get("save_version")}
	var current := catalog_hash()
	var id := str(data.setup.get("mission_id", ""))
	var expected := str(data.setup.get("content", ""))
	if data.get("catalog_hash") == PRE_PACKAGES and current == FIRST_CORE:
		if id == "girit_recon":
			expected = FIRST_GIRIT
	elif str(data.get("catalog_hash", "")) != current:
		return {"status": "catalog", "data": data, "error": "game data changed since the mission was saved"}
	if not expected.is_empty():
		if catalog == null:
			catalog = load("res://scripts/data/catalog_loader.gd").new()
			catalog.load_all()
		if catalog.get_mission(id).get("fingerprint", "") != expected:
			return {"status": "content", "data": data, "error": "missing or incompatible package: " + id}
	return {"status": "ok", "data": data, "error": ""}


## Görev bitti, bırakıldı ya da kayıt yüklenemez: dosya kaldırılır. Okunamayan kayıt `.bak` olarak saklanır.
static func delete(keep_backup := false) -> void:
	if not exists():
		return
	if keep_backup:
		DirAccess.copy_absolute(file_path(), file_path() + ".bak")
	DirAccess.remove_absolute(file_path())


## Oyun verisi dosyalarının özeti (SHA-256).
static func catalog_hash() -> String:
	if forced_catalog_hash != "":
		return forced_catalog_hash
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	for data_path in DATA_PATHS:
		context.update(data_path.to_utf8_buffer())
		context.update(FileAccess.get_file_as_bytes(data_path))
	return context.finish().hex_encode()


## Ondalık sayılar dosyaya 64 bitlik karşılığıyla ("f64:<tam sayı>") yazılır: JSON okuyucusu ondalık metni her zaman
## aynı bitlere geri çevirmez, eşdeğerlik (kaydet → yükle = kesintisiz oynatma) ise son bite kadar aynılık ister.
const FLOAT_TAG := "f64:"


static func _encode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var bytes := PackedByteArray()
			bytes.resize(8)
			bytes.encode_double(0, value)
			return FLOAT_TAG + str(bytes.decode_s64(0))
		TYPE_DICTIONARY:
			var result := {}
			for key in value:
				result[key] = _encode(value[key])
			return result
		TYPE_ARRAY:
			return (value as Array).map(_encode)
	return value


static func _decode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_STRING:
			if not (value as String).begins_with(FLOAT_TAG):
				return value
			var bytes := PackedByteArray()
			bytes.resize(8)
			bytes.encode_s64(0, (value as String).trim_prefix(FLOAT_TAG).to_int())
			return bytes.decode_double(0)
		TYPE_DICTIONARY:
			var result := {}
			for key in value:
				result[key] = _decode(value[key])
			return result
		TYPE_ARRAY:
			return (value as Array).map(_decode)
	return value


# --- Dönüştürme yardımcıları (JSON'da vektör ve 64 bit tam sayı yoktur) ---------------------------------------

static func vec(value: Vector2) -> Array:
	return [value.x, value.y]


static func to_vec(value: Variant, fallback := Vector2.ZERO) -> Vector2:
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != 2:
		return fallback
	return Vector2(float(value[0]), float(value[1]))


## {anahtar: sayı} sözlüğünü tam sayı değerlerle geri kurar (JSON sayıları ondalıklı okunur).
static func int_map(value: Variant) -> Dictionary:
	var result := {}
	if typeof(value) == TYPE_DICTIONARY:
		for key in value:
			result[str(key)] = int(value[key])
	return result
