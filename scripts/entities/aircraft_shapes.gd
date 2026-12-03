extends RefCounted
## Uçak siluetleri (üstten görünüş, burun yukarı). Noktalar `visual.size` ile ölçeklenen birimlerdir.
## Her siluet birkaç basit çokgenden oluşur; stilize çizimdir, ölçekli model değildir.
## `props`: pervane merkezleri (jet uçaklarda boş).

const IDS := ["tb2", "anka", "akinci", "flying_wing", "delta_canard"]


static func get_shape(shape_id: String) -> Dictionary:
	match shape_id:
		"tb2":
			return {"parts": [
				_mirrored([Vector2(0, -0.8), Vector2(0.14, -0.55), Vector2(0.12, 0.25), Vector2(0, 0.35)]),
				_mirrored([Vector2(0, -0.2), Vector2(1.2, -0.14), Vector2(1.2, 0.04), Vector2(0, 0.08)]),
				_rect(0.27, 0.0, 0.08, 0.85), _rect(-0.35, 0.0, 0.08, 0.85),
				_mirrored([Vector2(0, 0.6), Vector2(0.35, 0.8), Vector2(0.33, 0.95), Vector2(0, 0.76)]),
			], "props": [Vector2(0, 0.38)]}
		"anka":
			return {"parts": [
				_mirrored([Vector2(0, -1.0), Vector2(0.18, -0.82), Vector2(0.18, -0.55), Vector2(0.1, -0.35),
					Vector2(0.09, 0.7), Vector2(0, 0.8)]),
				_mirrored([Vector2(0, -0.18), Vector2(1.25, -0.05), Vector2(1.25, 0.08), Vector2(0, 0.1)]),
				_mirrored([Vector2(0, 0.48), Vector2(0.55, 0.88), Vector2(0.48, 1.0), Vector2(0, 0.72)]),
			], "props": [Vector2(0, 0.84)]}
		"akinci":
			return {"parts": [
				_mirrored([Vector2(0, -1.0), Vector2(0.16, -0.75), Vector2(0.16, 0.5), Vector2(0, 0.9)]),
				_mirrored([Vector2(0, -0.28), Vector2(0.5, -0.2), Vector2(1.25, 0.1), Vector2(1.22, 0.22),
					Vector2(0.5, 0.08), Vector2(0, 0.1)]),
				_rect(0.4, -0.45, 0.17, 0.65), _rect(-0.57, -0.45, 0.17, 0.65),
				_mirrored([Vector2(0, 0.62), Vector2(0.55, 0.72), Vector2(0.55, 0.9), Vector2(0, 0.84)]),
			], "props": [Vector2(0.485, -0.47), Vector2(-0.485, -0.47)]}
		"flying_wing":
			return {"parts": [
				_mirrored([Vector2(0, -0.8), Vector2(0.25, -0.45), Vector2(1.2, 0.38), Vector2(1.05, 0.6),
					Vector2(0.55, 0.32), Vector2(0.3, 0.62), Vector2(0, 0.4)]),
			], "props": []}
		"delta_canard":
			return {"parts": [
				_mirrored([Vector2(0, -1.2), Vector2(0.1, -0.85), Vector2(0.18, -0.2), Vector2(0.18, 0.75), Vector2(0, 0.85)]),
				_mirrored([Vector2(0, -0.72), Vector2(0.45, -0.42), Vector2(0.42, -0.3), Vector2(0, -0.36)]),
				_mirrored([Vector2(0, -0.2), Vector2(0.82, 0.52), Vector2(0.8, 0.7), Vector2(0, 0.62)]),
				PackedVector2Array([Vector2(0.14, 0.45), Vector2(0.4, 0.92), Vector2(0.24, 0.98), Vector2(0.08, 0.75)]),
				PackedVector2Array([Vector2(-0.14, 0.45), Vector2(-0.08, 0.75), Vector2(-0.24, 0.98), Vector2(-0.4, 0.92)]),
			], "props": []}
	return {}


## Sağ yarıdan (ilk ve son nokta orta eksende) iki tarafa simetrik çokgen üretir.
static func _mirrored(right: Array) -> PackedVector2Array:
	var points := PackedVector2Array(right)
	for i in range(right.size() - 2, 0, -1):
		points.append(Vector2(-right[i].x, right[i].y))
	return points


static func _rect(x: float, y: float, width: float, height: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + width, y), Vector2(x + width, y + height), Vector2(x, y + height)])
