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
		for i in count:
			var t := float(i) / float(count)
			phase += lerpf(float(seg["start_freq"]), float(seg["end_freq"]), t) / float(mix_rate)
			var amplitude := float(seg["volume"])
			if seg["fade"] == "linear":
				amplitude *= 1.0 - t
			amplitude *= minf(1.0, minf(float(i) / edge, float(count - i) / edge))
			var value := int(clampf(_wave(seg["waveform"], phase, rng) * amplitude, -1.0, 1.0) * 32767.0)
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


## Beklenen örnek sayısı (test ve süre hesabı için).
static func sample_count(sound: Dictionary, mix_rate: int) -> int:
	var total := 0
	for seg in sound["segments"]:
		total += int(float(seg["duration"]) * mix_rate)
	return total
