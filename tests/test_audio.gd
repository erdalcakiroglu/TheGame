extends SceneTree
## Ses testi: üretilen sesler, katalog doğrulaması ve çalıcı davranışı. Çalıştırma:
##   godot --headless --path . --script tests/test_audio.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SoundBank := preload("res://scripts/core/sound_bank.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const TEST_SAVE := "user://test_audio_save.json"
const TEST_OPTIONS := "user://test_options.json"

var _failed := 0
var _total := 0


func _init() -> void:
	OptionsService.path = TEST_OPTIONS
	SaveService.path = TEST_SAVE   # gerçek kayda dokunulmaz
	_clean_save()
	DirAccess.remove_absolute(TEST_OPTIONS)
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	load("res://tests/fixed_balance.gd").pin_scenarios(catalog)
	var rate := int(catalog.settings["audio_settings"]["mix_rate"])
	var sounds: Array = catalog.get_all_sounds()
	_check("17 ses tanımlı", sounds.size() == 17, sounds.size())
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

	SoundBank.warm_up(catalog)
	_check("hazırlık tüm sesleri önbelleğe alır", sounds.all(func(s): return SoundBank._cache.has("%s@%d" % [s["id"], rate]))
		and catalog.get_all_engines().all(func(e): return SoundBank._cache.has("%s@%d" % [e["id"], rate])), SoundBank._cache.keys())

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

	_test_volume(sfx)
	await _test_engine(catalog, rate)

	var bad := CatalogLoader.new()
	var path := "user://bad_sounds.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"schema_version":1,"sounds":[{"id":"x","segments":[{"waveform":"saw","start_freq":-1,"end_freq":100,"duration":0,"volume":2,"fade":"none"}]}]}')
	f.close()
	var paths: Dictionary = CatalogLoader.DEFAULT_PATHS.duplicate()
	paths["sounds"] = path
	_check("bozuk ses verisi reddedilir", not bad.load_all(paths), [])
	_check("hatalar raporlanır", bad.errors.size() >= 2, bad.errors)

	DirAccess.remove_absolute(TEST_OPTIONS)
	print("\n%d test, %d başarısız" % [_total, _failed])
	_clean_save()
	quit(1 if _failed > 0 else 0)


func _test_volume(sfx: Node) -> void:
	_check("varsayılan ses %100", SfxPlayer.volume_percent == 100, SfxPlayer.volume_percent)
	SfxPlayer.set_volume(50)
	_check("ses seviyesi kaydedilir", OptionsService.load_volume_percent(100) == 50, [])
	sfx.play("click")
	var player: AudioStreamPlayer = sfx._players[(sfx._next_voice + sfx._players.size() - 1) % sfx._players.size()]
	_check("yarı seviye yaklaşık 6 dB kısar", absf(player.volume_db - (-6.0 + linear_to_db(0.5))) < 0.01, player.volume_db)
	SfxPlayer.set_volume(0)
	_check("sıfır seviyede çalmaz", not sfx.play("click"), [])
	var file := FileAccess.open(TEST_OPTIONS, FileAccess.WRITE)
	file.store_string("bozuk{")
	file.close()
	_check("bozuk seçenek dosyası varsayılana döner", OptionsService.load_volume_percent(100) == 100, [])
	SfxPlayer.set_volume(100)


func _test_engine(catalog: RefCounted, rate: int) -> void:
	_check("iki motor sesi tanımlı", catalog.get_all_engines().size() == 2, [])
	for engine in catalog.get_all_engines():
		var stream := SoundBank.synthesize_loop(engine, rate)
		var peak := 0
		var clipped := 0
		for i in range(0, stream.data.size(), 2):
			var value := absi(stream.data.decode_s16(i))
			peak = maxi(peak, value)
			if value >= 32767:
				clipped += 1
		_check("%s: döngülü ve süresi doğru" % engine["id"], stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
			and stream.loop_end == int(float(engine["duration"]) * rate), stream.loop_end)
		_check("%s: sessiz değil, taşma yok" % engine["id"], peak > 3000 and clipped == 0, [peak, clipped])
	Texts.load_locale("tr")
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "sample_standard")
	for i in 3:
		await process_frame
	var scene := current_scene
	var engine: Node = scene._engine_sound
	engine.update()
	_check("yerdeyken motor susar", not engine.player.playing, [])
	scene._aircraft.command_move(scene._aircraft.position + Vector2(0, -500))
	for i in 20:
		scene._aircraft.tick(0.1)
	engine.update()
	_check("havadayken motor çalar", engine.player.playing, [])
	_check("seyirde perde en yüksek", is_equal_approx(engine.player.pitch_scale, 1.05), engine.player.pitch_scale)
	scene._clock.set_speed(0.0)
	engine.update()
	_check("duraklatınca susar", not engine.player.playing, [])
	scene._clock.set_speed(1.0)
	SfxPlayer.muted = true
	engine.update()
	_check("ses kapalıyken susar", not engine.player.playing, [])
	SfxPlayer.muted = false
	engine.set_process(false)
	engine.update()
	var full_db: float = engine.player.volume_db
	var full_pitch: float = engine.player.pitch_scale
	scene._aircraft.phase = scene._aircraft.Phase.PARKED
	engine.update(1.0)
	_check("inişte ses azalarak sürer", engine.player.playing and engine.player.volume_db < full_db - 3.0
		and engine.player.pitch_scale < full_pitch, [engine.player.volume_db, engine.player.pitch_scale])
	engine.update(2.0)
	_check("sönme süresi sonunda motor durur", not engine.player.playing, [])
	scene._aircraft.phase = scene._aircraft.Phase.ENROUTE
	engine.update()
	var released: AudioStreamPlayer = engine.player
	engine.release()
	_check("görev bitince çalar sahneden ayrılır ve sürer", engine.player == null and released.get_parent() == root
		and released.playing, [released.get_parent()])
	await create_timer(float(catalog.settings["audio_settings"]["engine_fade_out_seconds"]) + 0.3).timeout
	_check("sönünce silinir", not is_instance_valid(released), [])
	_check("görevde ses ayarı var", scene._hud.volume_control != null and scene._hud.volume_control.slider.value == 100, [])
	scene.queue_free()
	current_scene = null
	await process_frame


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)


func _clean_save() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".old", TEST_SAVE + ".bak", TEST_SAVE + ".tmp"]:
		DirAccess.remove_absolute(path)
