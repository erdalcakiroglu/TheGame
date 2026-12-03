extends SceneTree
## Ses testi: üretilen sesler, katalog doğrulaması ve çalıcı davranışı. Çalıştırma:
##   godot --headless --path . --script tests/test_audio.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SoundBank := preload("res://scripts/core/sound_bank.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")

var _failed := 0
var _total := 0


func _init() -> void:
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	var rate := int(catalog.settings["audio_settings"]["mix_rate"])
	var sounds: Array = catalog.get_all_sounds()
	_check("14 ses tanımlı", sounds.size() == 14, sounds.size())
	for s in sounds:
		var id: String = s["id"]
		var stream := SoundBank.synthesize(s, rate)
		_check("%s: örnek sayısı = süre × hız" % id, stream.data.size() == SoundBank.sample_count(s, rate) * 2, stream.data.size())
		_check("%s: boş değil" % id, stream.data.size() > 0, [])
		var peak := 0
		for i in range(0, stream.data.size(), 2):
			peak = maxi(peak, absi(stream.data.decode_s16(i)))
		_check("%s: genlik aralıkta ve sessiz değil" % id, peak > 0 and peak <= 32767, peak)
	var a := SoundBank.synthesize(catalog.get_sound("explosion"), rate)
	var b := SoundBank.synthesize(catalog.get_sound("explosion"), rate)
	_check("aynı ses deterministik", a.data == b.data, [])
	_check("farklı sesler farklı", a.data != SoundBank.synthesize(catalog.get_sound("click"), rate).data, [])
	_check("önbellek aynı nesneyi döner", SoundBank.get_stream(catalog.get_sound("click"), rate) == SoundBank.get_stream(catalog.get_sound("click"), rate), [])

	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	root.add_child(sfx)
	await process_frame
	SfxPlayer.muted = false
	_check("ses çalar", sfx.play("click"), [])
	_check("bilinmeyen ses false", not sfx.play("yok"), [])
	var first: int = sfx._next_voice
	sfx.play("hit")
	_check("kanallar sırayla döner", sfx._next_voice == (first + 1) % sfx._players.size(), sfx._next_voice)
	SfxPlayer.muted = true
	_check("sessizde çalmaz", not sfx.play("click"), [])
	SfxPlayer.muted = false
	var holder := Control.new()
	var button := Button.new()
	holder.add_child(button)
	sfx.attach_buttons(holder)
	_check("düğmeye tıklama sesi bağlanır", button.pressed.get_connections().size() == 1, [])

	var bad := CatalogLoader.new()
	var path := "user://bad_sounds.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"schema_version":1,"sounds":[{"id":"x","segments":[{"waveform":"saw","start_freq":-1,"end_freq":100,"duration":0,"volume":2,"fade":"none"}]}]}')
	f.close()
	var paths: Dictionary = CatalogLoader.DEFAULT_PATHS.duplicate()
	paths["sounds"] = path
	_check("bozuk ses verisi reddedilir", not bad.load_all(paths), [])
	_check("hatalar raporlanır", bad.errors.size() >= 2, bad.errors)

	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
