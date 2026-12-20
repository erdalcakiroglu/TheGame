extends RefCounted
## Paket haritasının arazi yüksekliği (oyun birimi; deniz 0 ve altı), sahne kurmadan okunur (`terrain.bin`, GRT2).
## Gün geçişinde savunmanın yeni mevzisi gibi kurallar kullanır; bölgeler gerektikçe açılır.

const STEP := float(preload("res://scripts/data/content_packages.gd").STEP)
const SIDE := 512
const SEA := -3.0

var _tiles := {}    # Vector2i → sıkıştırılmış bölge
var _open := {}     # Vector2i → yükseklikler


static func open(path: String) -> RefCounted:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != "GRT2":
		return null
	var width := file.get_32()
	var height := file.get_32()
	if file.get_32() != SIDE:
		return null
	var count := file.get_32()
	var result := new()
	var origin := Vector2i(width / (2 * SIDE), height / (2 * SIDE))
	for i in count:
		var coords := file.get_buffer(8)
		var size := file.get_32()
		result._tiles[Vector2i(coords.decode_s32(0), coords.decode_s32(4)) + origin] = file.get_buffer(size)
	return result


func height(point: Vector2) -> float:
	var sample := Vector2i((point / STEP).floor())
	if sample.x < 0 or sample.y < 0:
		return SEA
	var key := sample / SIDE
	if not _open.has(key):
		if not _tiles.has(key):
			return SEA
		var bytes: PackedByteArray = (_tiles[key] as PackedByteArray).decompress(SIDE * SIDE * 12, FileAccess.COMPRESSION_DEFLATE)
		_open[key] = bytes.slice(0, SIDE * SIDE * 4).to_float32_array()
	var local := sample - key * SIDE
	return _open[key][local.y * SIDE + local.x]
