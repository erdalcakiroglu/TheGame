extends RefCounted
## Basit sesler kodla üretilir (ses dosyası yok). Her ses, data/sounds.json içindeki parçaların
## (dalga biçimi, frekans geçişi, süre, seviye) art arda eklenmesiyle oluşur.
## Gürültü için ses kimliğinden türetilen sabit seed kullanılır: aynı ses her zaman aynı çıkar,
## oyun rastgeleliğine (görev seed'i) dokunulmaz.

static var _cache: Dictionary = {}   # "kimlik@örnekleme" -> AudioStreamWAV

const EDGE_SECONDS := 0.003   # ses başı/sonu tıkırtısını önleyen çok kısa yumuşatma


static func get_stream(sound: Dictionary, mix_rate: int) -> AudioStreamWAV:
	var key := "%s@%d" % [sound["id"], mix_rate]
	if not _cache.has(key):
		_cache[key] = synthesize(sound, mix_rate)
	return _cache[key]


static func synthesize(sound: Dictionary, mix_rate: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = str(sound["id"]).hash()
	var data := PackedByteArray()
	var edge := maxi(1, int(EDGE_SECONDS * mix_rate))
	for seg in sound["segments"]:
		var count := int(float(seg["duration"]) * mix_rate)
		var start_offset := data.size()
		data.resize(start_offset + count * 2)
		var phase := 0.0
		var smoothing := float(seg.get("smoothing", 0.0))   # gürültüyü boğuklaştırır
		var gain := sqrt((1.0 + smoothing) / (1.0 - smoothing))
		var held := 0.0
		for i in count:
			var t := float(i) / float(count)
			phase += lerpf(float(seg["start_freq"]), float(seg["end_freq"]), t) / float(mix_rate)
			var amplitude := float(seg["volume"])
			if seg["fade"] == "linear":
				amplitude *= 1.0 - t
			amplitude *= minf(1.0, minf(float(i) / edge, float(count - i) / edge))
			var sample := _wave(seg["waveform"], phase, rng)
			if smoothing > 0.0:
				held = lerpf(sample, held, smoothing)
				sample = held * gain
			var value := int(clampf(sample * amplitude, -1.0, 1.0) * 32767.0)
			data.encode_s16(start_offset + i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream


static func _wave(waveform: String, phase: float, rng: RandomNumberGenerator) -> float:
	match waveform:
		"sine":
			return sin(TAU * phase)
		"square":
			return 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
		"triangle":
			return 4.0 * absf(fposmod(phase, 1.0) - 0.5) - 1.0
		_:
			return rng.randf_range(-1.0, 1.0)


## Tüm efekt ve motor seslerini önceden üretir: oyun sırasında ilk çalışta takılma olmaz.
static func warm_up(catalog: RefCounted) -> void:
	var mix_rate := int(catalog.settings["audio_settings"]["mix_rate"])
	for sound in catalog.get_all_sounds():
		get_stream(sound, mix_rate)
	for engine in catalog.get_all_engines():
		get_loop(engine, mix_rate)


## Döngüsel motor sesi (önbellekli).
static func get_loop(engine: Dictionary, mix_rate: int) -> AudioStreamWAV:
	var key := "%s@%d" % [engine["id"], mix_rate]
	if not _cache.has(key):
		_cache[key] = synthesize_loop(engine, mix_rate)
	return _cache[key]


## Katmanları toplar; `smoothing` gürültüyü yumuşatır, tremolo pervane vuruşu gibi seviye dalgalandırır.
static func synthesize_loop(engine: Dictionary, mix_rate: int) -> AudioStreamWAV:
	var count := int(float(engine["duration"]) * mix_rate)
	var mix := PackedFloat32Array()
	mix.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = str(engine["id"]).hash()
	for layer in engine["layers"]:
		var samples := PackedFloat32Array()
		samples.resize(count)
		for i in count:
			samples[i] = _wave(layer["waveform"], float(layer["freq"]) * i / mix_rate, rng)
		var smoothing := float(layer["smoothing"])
		if smoothing > 0.0:
			var gain := sqrt((1.0 + smoothing) / (1.0 - smoothing))   # süzgeçte kaybolan seviyeyi geri verir
			var held := 0.0
			for value in samples:   # ilk geçiş: döngü başı sonuyla uyuşsun
				held = lerpf(value, held, smoothing)
			for i in count:
				held = lerpf(samples[i], held, smoothing)
				samples[i] = held * gain
		for i in count:
			mix[i] += samples[i] * float(layer["volume"])
	var data := PackedByteArray()
	data.resize(count * 2)
	var depth := float(engine["tremolo_depth"])
	for i in count:
		var beat := 1.0 - depth * 0.5 * (1.0 - cos(TAU * float(engine["tremolo_freq"]) * i / mix_rate))
		data.encode_s16(i * 2, int(clampf(mix[i] * beat, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


## Beklenen örnek sayısı (test ve süre hesabı için).
static func sample_count(sound: Dictionary, mix_rate: int) -> int:
	var total := 0
	for seg in sound["segments"]:
		total += int(float(seg["duration"]) * mix_rate)
	return total
